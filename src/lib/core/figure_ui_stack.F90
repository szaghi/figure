!< figure_ui_stack, the core's style and font stacks: colours, style variables, fonts pushed and popped; error recovery.
module figure_ui_stack
!< figure_ui_stack, the core's style and font stacks: colours, style variables, fonts pushed and popped; error recovery.
!<
!< szaghi/figure#15 P18, Implementation B of the core, over figure_ui_context and figure_ui_layout. Dear ImGui 1.93's
!< scoped style changes (imgui.cpp), each a stack in the context (`ctx%color_stack_*`, `ctx%var_stack_*`,
!< `ctx%font_stack_*`) of integer handles and values, allocated once and grown by doubling, never per frame:
!<
!< - colours: `ui_push_style_color` (`PushStyleColor(idx, ImU32)`: the packed colour converted as
!<   `ColorConvertU32ToFloat4`; `PushStyleColor(idx, ImVec4)`), `ui_pop_style_color(count)` (`PopStyleColor`: the
!<   values before the pushes, newest first);
!< - style variables, by `ImGuiStyleVar` (`ImGuiStyleVar_*`, mapped to figure_ui_style's fields by
!<   `ui_style_var_field`): `ui_push_style_var` (`PushStyleVar(idx, float)`, `PushStyleVar(idx, ImVec2)`: a variable
!<   of the other kind is an error, nothing pushed), `ui_push_style_var_x`, `ui_push_style_var_y` (`PushStyleVarX`,
!<   `PushStyleVarY`: one component of a pair), and by figure_ui_style's field index (any field FIGURE's
!<   `ig_push_style_var` reaches by name, figure_native.cpp's `fig_push_style_var`, its booleans and integers too):
!<   `ui_push_style_field`; `ui_pop_style_var(count)` (`PopStyleVar`, and `fig_pop_style(1, n)`) pops either;
!< - fonts: `ui_push_font(font, size_base)` (`PushFont(font, font_size_base)` of 1.92's dynamic fonts: the font (0:
!<   the current one) at a size before scaling (0: the current one), the font and both sizes before the push kept),
!<   `ui_pop_font` (`PopFont`: the font and both sizes restored). As `SetCurrentFont` and `UpdateCurrentFontSize`, the
!<   context's size (`ctx%font_size`, `g.FontSize`) is the size before scaling times the style's `FontScaleMain` and
!<   `FontScaleDpi`, rounded (`IM_ROUND`) and clamped to [1, 512], and the style's `FontSizeBase` is the size before
!<   scaling (`g.FontSizeBase`, which this core keeps in the style; when 0, the context's size stands for it). Texts
!<   are then measured and drawn at that size: their glyphs come from the atlas' bake of that size (figure_ui_atlas,
!<   made on demand as `ImFont::GetFontBaked`), the lists keep drawing with the atlas' texture (one atlas: Dear ImGui's
!<   `_SetTexture(atlas->TexRef)` changes nothing), the atlas' coordinates refreshed if loading glyphs replaced it;
!< - error recovery (`io.ConfigErrorRecovery`, `ctx%config_error_recovery`, on by default): the stacks' sizes are kept
!<   at each `Begin` and after `NewFrame` (`ui_error_recovery_store_state`, `ErrorRecoveryStoreState`); `End` brings
!<   them back (`ui_error_recovery_window_state`, `ErrorRecoveryTryToRecoverWindowState`: the groups ended, the
!<   disabled blocks ended, the colours popped, the item flags popped, the variables popped, the fonts popped, in Dear
!<   ImGui's order) and `EndFrame` ends the windows left open first (figure_ui_window). Each repair, and each pop
!<   without a push, is Dear ImGui's `IM_ASSERT_USER_ERROR` (`ui_error_log`, `ErrorLog`): counted in
!<   `ctx%error_count` and handed with Dear ImGui's message text to the context's error callback (`ctx%error_callback`,
!<   `g.ErrorCallback`, set by FIGURE's scope record: implementation B's figure_core_scope); its assertion switch
!<   (`ctx%config_error_recovery_enable_assert`, `io.ConfigErrorRecoveryEnableAssert`) kept and reported, never
!<   asserting (`IM_ASSERT` of a release build, which FIGURE's native layer is); the log and the tooltip off (FIGURE's
!<   scope record repairs its own scopes and reports them). Not repaired here: the ID
!<   stack and the tree depth (each window's own, reset at its next `Begin`), tables, tab bars, multi-selections,
!<   menu bars and focus scopes (P21-P24).
!<
!< `PushItemFlag`, `PopItemFlag` (figure_ui_context) and `PushTextWrapPos`, `PopTextWrapPos` (figure_ui_layout) were
!< stacks already. Dear ImGui's `DebugFlashStyleColor` (a debug tool) is not modelled.
use, intrinsic :: iso_c_binding, only : c_associated, c_char, c_f_procpointer, c_float, c_int32_t, c_loc, c_null_char, &
                                        c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int32
use figure_ui_context
use figure_ui_layout, only : ui_end_group
use figure_ui_style, only : style_get_var, style_set_var, style_var_kind, UI_STYLE_FLOAT, UI_STYLE_VEC2, UI_STYLE_VARS, &
                            UI_COL_COUNT

implicit none
private
public :: ui_push_style_color, ui_pop_style_color
public :: ui_push_style_var, ui_push_style_var_x, ui_push_style_var_y, ui_push_style_field, ui_pop_style_var
public :: ui_push_font, ui_pop_font, ui_font_size_base, ui_style_var_field
public :: ui_error_recovery_store_state, ui_error_recovery_store_begin, ui_error_recovery_window_state, ui_error_log
public :: UI_SS_WINDOWS, UI_SS_GROUPS, UI_SS_DISABLED, UI_SS_COLORS, UI_SS_ITEM_FLAGS, UI_SS_VARS, UI_SS_FONTS, UI_SS_COUNT

integer(int32), parameter :: UI_SS_WINDOWS = 1_int32    !< Stack sizes: the Begin stack (`SizeOfWindowStack`).
integer(int32), parameter :: UI_SS_GROUPS = 2_int32     !< ... the groups (`SizeOfGroupStack`).
integer(int32), parameter :: UI_SS_DISABLED = 3_int32   !< ... the disabled blocks (`SizeOfDisabledStack`).
integer(int32), parameter :: UI_SS_COLORS = 4_int32     !< ... the colours (`SizeOfColorStack`).
integer(int32), parameter :: UI_SS_ITEM_FLAGS = 5_int32 !< ... the item flags (`SizeOfItemFlagsStack`).
integer(int32), parameter :: UI_SS_VARS = 6_int32       !< ... the style variables (`SizeOfStyleVarStack`).
integer(int32), parameter :: UI_SS_FONTS = 7_int32      !< ... the fonts (`SizeOfFontStack`).
integer(int32), parameter :: UI_SS_COUNT = 7_int32      !< Stack sizes kept.
integer(int32), parameter :: STACK_FIRST = 16_int32     !< Entries of a stack's first allocation.
integer(int32), parameter :: STYLE_VAR_COUNT = 45_int32 !< `ImGuiStyleVar_COUNT`.
integer(int32), parameter :: STYLE_VAR_FIELDS(0:STYLE_VAR_COUNT - 1) = [ &
   1, 2, 3, 4, 5, 7, 8, 10, 11, 12, 13, 14, 15, 16, 17, 18, 21, 19, 23, 24, 25, 26, 27, 29, 30, 31, 32, 33, 34, 37, 38, &
   39, 40, 42, 43, 44, 45, 46, 51, 52, 54, 55, 56, 57, 61] !< figure_ui_style's field of each `ImGuiStyleVar` (imgui.cpp's
                                                           !< `GStyleVarsInfo` order).
real(c_float),  parameter :: FONT_SIZE_MAX = 512.0_c_float !< IMGUI_FONT_SIZE_MAX [pixels].
integer,        parameter :: ERROR_MSG_LEN = 255           !< An error's message handed to the callback, at most.

abstract interface
   subroutine error_callback_fn(ctx, user_data, msg) bind(C)
   !< `ImGuiErrorCallback`: `void (*)(ImGuiContext* ctx, void* user_data, const char* msg)`.
   import :: c_ptr
   implicit none
   type(c_ptr), value :: ctx       !< Context (B: null, its context is not a C object).
   type(c_ptr), value :: user_data !< `ErrorCallbackUserData` (null).
   type(c_ptr), value :: msg       !< The message, NUL-terminated.
   endsubroutine error_callback_fn
endinterface

interface ui_push_style_color
   !< `PushStyleColor(idx, ImU32)`, `PushStyleColor(idx, ImVec4)`.
   module procedure push_style_color_u32, push_style_color_vec4
endinterface ui_push_style_color

interface ui_push_style_var
   !< `PushStyleVar(idx, float)`, `PushStyleVar(idx, ImVec2)`.
   module procedure push_style_var_float, push_style_var_vec2
endinterface ui_push_style_var

contains
   ! colours

   subroutine push_style_color_u32(ctx, idx, col)
   !< `PushStyleColor(idx, ImU32 col)`: the colour `idx` set to the packed colour (`ColorConvertU32ToFloat4`) until
   !< `ui_pop_style_color`.
   type(ui_context),   intent(inout) :: ctx !< Context.
   integer(int32),     intent(in)    :: idx !< Colour (`ImGuiCol_*`).
   integer(c_int32_t), intent(in)    :: col !< Packed colour (`IM_COL32`: R in the low byte).
   real(c_float), parameter          :: S = 1.0_c_float / 255.0_c_float !< 1/255.
   real(c_float)                     :: c(4) !< Components.
   integer(int32)                    :: k    !< Component.

   do k = 1_int32, 4_int32
      c(k) = real(iand(ishft(col, -8_int32 * (k - 1_int32)), 255_c_int32_t), c_float) * S
   enddo
   call push_style_color_vec4(ctx, idx, c)
   endsubroutine push_style_color_u32

   subroutine push_style_color_vec4(ctx, idx, col)
   !< `PushStyleColor(idx, const ImVec4 &col)`: the colour `idx` set until `ui_pop_style_color`.
   type(ui_context), intent(inout) :: ctx    !< Context.
   integer(int32),   intent(in)    :: idx    !< Colour (`ImGuiCol_*`).
   real(c_float),    intent(in)    :: col(4) !< r, g, b, a.
   integer(int32), allocatable     :: gi(:)  !< Indices grown (only when full).
   real(c_float),  allocatable     :: gv(:,:) !< Values grown.

   if (idx < 0_int32 .or. idx >= UI_COL_COUNT) then
      ctx%error_count = ctx%error_count + 1_int32
      return
   endif
   if (.not. allocated(ctx%color_stack_idx)) allocate(ctx%color_stack_idx(STACK_FIRST), ctx%color_stack_val(4, STACK_FIRST))
   if (ctx%n_color_stack >= size(ctx%color_stack_idx, kind=int32)) then
      allocate(gi(2_int32 * ctx%n_color_stack), gv(4, 2_int32 * ctx%n_color_stack))
      gi(1:ctx%n_color_stack) = ctx%color_stack_idx(1:ctx%n_color_stack)
      gv(:, 1:ctx%n_color_stack) = ctx%color_stack_val(:, 1:ctx%n_color_stack)
      call move_alloc(gi, ctx%color_stack_idx)
      call move_alloc(gv, ctx%color_stack_val)
   endif
   ctx%n_color_stack = ctx%n_color_stack + 1_int32
   ctx%color_stack_idx(ctx%n_color_stack) = idx
   ctx%color_stack_val(:, ctx%n_color_stack) = ctx%style%colors(:, idx)
   ctx%style%colors(:, idx) = col
   endsubroutine push_style_color_vec4

   subroutine ui_pop_style_color(ctx, count)
   !< `PopStyleColor(count)`: the last `count` colours pushed (default 1) back to their values before; more pops than
   !< pushes is an error (counted), the pushes there are popped.
   type(ui_context), intent(inout)        :: ctx   !< Context.
   integer(int32),   intent(in), optional :: count !< Pops (default 1).
   integer(int32)                         :: n     !< Pops left.

   n = 1_int32
   if (present(count)) n = count
   if (ctx%n_color_stack < n) then
      call ui_error_log(ctx, 'Calling PopStyleColor() too many times!')
      n = ctx%n_color_stack
   endif
   do while (n > 0_int32)
      ctx%style%colors(:, ctx%color_stack_idx(ctx%n_color_stack)) = ctx%color_stack_val(:, ctx%n_color_stack)
      ctx%n_color_stack = ctx%n_color_stack - 1_int32
      n = n - 1_int32
   enddo
   endsubroutine ui_pop_style_color

   ! style variables

   pure function ui_style_var_field(idx) result(i)
   !< figure_ui_style's field index (`style_var_index`'s) of the `ImGuiStyleVar` `idx`; 0 if out of range.
   integer(int32), intent(in) :: idx !< `ImGuiStyleVar_*`.
   integer(int32)             :: i   !< Field index.

   i = 0_int32
   if (idx >= 0_int32 .and. idx < STYLE_VAR_COUNT) i = STYLE_VAR_FIELDS(idx)
   endfunction ui_style_var_field

   subroutine push_style_var_float(ctx, idx, val)
   !< `PushStyleVar(idx, float val)`: a one-number variable set until `ui_pop_style_var` (a pair's: an error, nothing
   !< pushed).
   type(ui_context), intent(inout) :: ctx  !< Context.
   integer(int32),   intent(in)    :: idx  !< Variable (`ImGuiStyleVar_*`).
   real(c_float),    intent(in)    :: val  !< Value.
   integer(int32)                  :: i    !< Field.
   real(c_float)                   :: v(2) !< Field's value.

   i = ui_style_var_field(idx)
   if (style_var_kind(i) /= UI_STYLE_FLOAT) then
      call ui_error_log(ctx, 'Calling PushStyleVar() variant with wrong type!')
      return
   endif
   call style_get_var(ctx%style, i, v)
   call push_var(ctx, i, v)
   v(1) = val
   call style_set_var(ctx%style, i, v)
   endsubroutine push_style_var_float

   subroutine push_style_var_vec2(ctx, idx, val)
   !< `PushStyleVar(idx, const ImVec2 &val)`: a pair set until `ui_pop_style_var` (a number's: an error, nothing pushed).
   type(ui_context), intent(inout) :: ctx    !< Context.
   integer(int32),   intent(in)    :: idx    !< Variable (`ImGuiStyleVar_*`).
   real(c_float),    intent(in)    :: val(2) !< Value (x, y).
   integer(int32)                  :: i      !< Field.
   real(c_float)                   :: v(2)   !< Field's value.

   i = ui_style_var_field(idx)
   if (style_var_kind(i) /= UI_STYLE_VEC2) then
      call ui_error_log(ctx, 'Calling PushStyleVar() variant with wrong type!')
      return
   endif
   call style_get_var(ctx%style, i, v)
   call push_var(ctx, i, v)
   call style_set_var(ctx%style, i, val)
   endsubroutine push_style_var_vec2

   subroutine ui_push_style_var_x(ctx, idx, val_x)
   !< `PushStyleVarX(idx, val_x)`: a pair's first component set until `ui_pop_style_var`.
   type(ui_context), intent(inout) :: ctx   !< Context.
   integer(int32),   intent(in)    :: idx   !< Variable (`ImGuiStyleVar_*`, a pair).
   real(c_float),    intent(in)    :: val_x !< x.

   call push_component(ctx, idx, 1_int32, val_x)
   endsubroutine ui_push_style_var_x

   subroutine ui_push_style_var_y(ctx, idx, val_y)
   !< `PushStyleVarY(idx, val_y)`: a pair's second component set until `ui_pop_style_var`.
   type(ui_context), intent(inout) :: ctx   !< Context.
   integer(int32),   intent(in)    :: idx   !< Variable (`ImGuiStyleVar_*`, a pair).
   real(c_float),    intent(in)    :: val_y !< y.

   call push_component(ctx, idx, 2_int32, val_y)
   endsubroutine ui_push_style_var_y

   subroutine push_component(ctx, idx, k, val)
   !< A pair's component `k` set until `ui_pop_style_var` (a number's variable: an error, nothing pushed).
   type(ui_context), intent(inout) :: ctx  !< Context.
   integer(int32),   intent(in)    :: idx  !< Variable (`ImGuiStyleVar_*`).
   integer(int32),   intent(in)    :: k    !< Component (1 x, 2 y).
   real(c_float),    intent(in)    :: val  !< Value.
   integer(int32)                  :: i    !< Field.
   real(c_float)                   :: v(2) !< Field's value.

   i = ui_style_var_field(idx)
   if (style_var_kind(i) /= UI_STYLE_VEC2) then
      call ui_error_log(ctx, 'Calling PushStyleVar() variant with wrong type!')
      return
   endif
   call style_get_var(ctx%style, i, v)
   call push_var(ctx, i, v)
   v(k) = val
   call style_set_var(ctx%style, i, v)
   endsubroutine push_component

   subroutine ui_push_style_field(ctx, i, val)
   !< The style's field `i` (figure_ui_style's `style_var_index`: any field FIGURE's `ig_push_style_var` reaches by
   !< name, a number, a pair, a logical or an integer) set to `val` as `style_set_var` takes it, until
   !< `ui_pop_style_var` (figure_native.cpp's `fig_push_style_var` of Dear ImGui's style); an unknown field: an
   !< error, nothing pushed.
   type(ui_context), intent(inout) :: ctx    !< Context.
   integer(int32),   intent(in)    :: i      !< Field index.
   real(c_float),    intent(in)    :: val(2) !< Value(s) (`style_set_var`'s).
   real(c_float)                   :: v(2)   !< Field's value.

   if (i < 1_int32 .or. i > UI_STYLE_VARS) then
      ctx%error_count = ctx%error_count + 1_int32
      return
   endif
   call style_get_var(ctx%style, i, v)
   call push_var(ctx, i, v)
   call style_set_var(ctx%style, i, val)
   endsubroutine ui_push_style_field

   subroutine push_var(ctx, i, v)
   !< A field and its value before the push on the stack (grown by doubling).
   type(ui_context), intent(inout) :: ctx   !< Context.
   integer(int32),   intent(in)    :: i     !< Field.
   real(c_float),    intent(in)    :: v(2)  !< Its value.
   integer(int32), allocatable     :: gi(:)  !< Indices grown (only when full).
   real(c_float),  allocatable     :: gv(:,:) !< Values grown.

   if (.not. allocated(ctx%var_stack_idx)) allocate(ctx%var_stack_idx(STACK_FIRST), ctx%var_stack_val(2, STACK_FIRST))
   if (ctx%n_var_stack >= size(ctx%var_stack_idx, kind=int32)) then
      allocate(gi(2_int32 * ctx%n_var_stack), gv(2, 2_int32 * ctx%n_var_stack))
      gi(1:ctx%n_var_stack) = ctx%var_stack_idx(1:ctx%n_var_stack)
      gv(:, 1:ctx%n_var_stack) = ctx%var_stack_val(:, 1:ctx%n_var_stack)
      call move_alloc(gi, ctx%var_stack_idx)
      call move_alloc(gv, ctx%var_stack_val)
   endif
   ctx%n_var_stack = ctx%n_var_stack + 1_int32
   ctx%var_stack_idx(ctx%n_var_stack) = i
   ctx%var_stack_val(:, ctx%n_var_stack) = v
   endsubroutine push_var

   subroutine ui_pop_style_var(ctx, count)
   !< `PopStyleVar(count)`: the last `count` variables pushed (default 1) back to their values before; more pops than
   !< pushes is an error (counted), the pushes there are popped.
   type(ui_context), intent(inout)        :: ctx   !< Context.
   integer(int32),   intent(in), optional :: count !< Pops (default 1).
   integer(int32)                         :: n     !< Pops left.

   n = 1_int32
   if (present(count)) n = count
   if (ctx%n_var_stack < n) then
      call ui_error_log(ctx, 'Calling PopStyleVar() too many times!')
      n = ctx%n_var_stack
   endif
   do while (n > 0_int32)
      call style_set_var(ctx%style, ctx%var_stack_idx(ctx%n_var_stack), ctx%var_stack_val(:, ctx%n_var_stack))
      ctx%n_var_stack = ctx%n_var_stack - 1_int32
      n = n - 1_int32
   enddo
   endsubroutine ui_pop_style_var

   ! fonts

   pure function ui_font_size_base(ctx) result(s)
   !< The current font size before scaling (`g.FontSizeBase`): the style's `FontSizeBase`, or the context's size when
   !< that is not set (0, a context whose font was set by `ui_set_font` alone).
   type(ui_context), intent(in) :: ctx !< Context.
   real(c_float)                :: s   !< Size [pixels].

   s = ctx%style%font_size_base
   if (s <= 0.0_c_float) s = ctx%font_size
   endfunction ui_font_size_base

   subroutine ui_push_font(ctx, font, size_base)
   !< `PushFont(font, font_size_base)`: texts measured and drawn with `font` (0: the current one) at `size_base`
   !< before scaling (0: the current size) until `ui_pop_font`; the font and its sizes before and after scaling kept.
   type(ui_context), intent(inout)        :: ctx       !< Context.
   integer(int32),   intent(in), optional :: font      !< Font (figure_ui_atlas handle; 0 or absent: the current).
   real(c_float),    intent(in), optional :: size_base !< Size before scaling [pixels] (0 or absent: the current).
   integer(int32), allocatable            :: gf(:)     !< Fonts grown (only when full).
   real(c_float),  allocatable            :: gs(:,:)   !< Sizes grown.
   integer(int32)                         :: f         !< Font.
   real(c_float)                          :: s         !< Size before scaling.

   f = ctx%font
   if (present(font)) then
      if (font > 0_int32) f = font
   endif
   if (.not. allocated(ctx%font_stack_font)) allocate(ctx%font_stack_font(STACK_FIRST), ctx%font_stack_size(2, STACK_FIRST))
   if (ctx%n_font_stack >= size(ctx%font_stack_font, kind=int32)) then
      allocate(gf(2_int32 * ctx%n_font_stack), gs(2, 2_int32 * ctx%n_font_stack))
      gf(1:ctx%n_font_stack) = ctx%font_stack_font(1:ctx%n_font_stack)
      gs(:, 1:ctx%n_font_stack) = ctx%font_stack_size(:, 1:ctx%n_font_stack)
      call move_alloc(gf, ctx%font_stack_font)
      call move_alloc(gs, ctx%font_stack_size)
   endif
   ctx%n_font_stack = ctx%n_font_stack + 1_int32
   ctx%font_stack_font(ctx%n_font_stack) = ctx%font
   ctx%font_stack_size(:, ctx%n_font_stack) = [ui_font_size_base(ctx), ctx%font_size]
   s = 0.0_c_float
   if (present(size_base)) s = size_base
   if (s <= 0.0_c_float) s = ui_font_size_base(ctx)
   call set_current_font(ctx, f, s, 0.0_c_float)
   endsubroutine ui_push_font

   subroutine ui_pop_font(ctx)
   !< `PopFont()`: the font and its sizes before the last `ui_push_font`; without a push, an error (counted).
   type(ui_context), intent(inout) :: ctx !< Context.

   if (ctx%n_font_stack <= 0_int32) then
      call ui_error_log(ctx, 'Calling PopFont() too many times!')
      return
   endif
   call set_current_font(ctx, ctx%font_stack_font(ctx%n_font_stack), ctx%font_stack_size(1, ctx%n_font_stack), &
                         ctx%font_stack_size(2, ctx%n_font_stack))
   ctx%n_font_stack = ctx%n_font_stack - 1_int32
   endsubroutine ui_pop_font

   subroutine set_current_font(ctx, f, size_before, size_after)
   !< `SetCurrentFont(font, size_before_scaling, size_after_scaling)` and `UpdateCurrentFontSize`: the font, the style's
   !< `FontSizeBase`, the context's size (`size_after` if positive, else `size_before` times the style's font scales),
   !< rounded and clamped as Dear ImGui's; the atlas' coordinates refreshed if it replaced its texture.
   type(ui_context), intent(inout) :: ctx         !< Context.
   integer(int32),   intent(in)    :: f           !< Font.
   real(c_float),    intent(in)    :: size_before !< Size before scaling [pixels].
   real(c_float),    intent(in)    :: size_after  !< Size after scaling [pixels] (0: computed).
   real(c_float)                   :: s           !< Final size.

   ctx%font = f
   ctx%style%font_size_base = size_before
   if (size_after > 0.0_c_float) then
      s = size_after
   else
      s = size_before
      s = s * ctx%style%font_scale_main
      s = s * ctx%style%font_scale_dpi
   endif
   s = im_round(s)
   s = im_clamp(s, 1.0_c_float, FONT_SIZE_MAX)
   ctx%font_size = s
   call ui_atlas_sync(ctx)
   endsubroutine set_current_font

   ! error recovery

   pure function ui_error_recovery_store_state(ctx) result(sizes)
   !< `ErrorRecoveryStoreState`: the stacks' sizes now (`UI_SS_*` rows).
   type(ui_context), intent(in) :: ctx                !< Context.
   integer(int32)               :: sizes(UI_SS_COUNT) !< Sizes.

   sizes(UI_SS_WINDOWS) = ctx%n_stack
   sizes(UI_SS_GROUPS) = ctx%n_groups
   sizes(UI_SS_DISABLED) = ctx%disabled_stack_size
   sizes(UI_SS_COLORS) = ctx%n_color_stack
   sizes(UI_SS_ITEM_FLAGS) = ctx%n_item_flags
   sizes(UI_SS_VARS) = ctx%n_var_stack
   sizes(UI_SS_FONTS) = ctx%n_font_stack
   endfunction ui_error_recovery_store_state

   subroutine ui_error_recovery_store_begin(ctx)
   !< The stacks' sizes at the `Begin` of the window on top of the Begin stack, kept with it (`StackSizesInBegin`).
   type(ui_context), intent(inout) :: ctx     !< Context.
   integer(int32), allocatable     :: g(:,:)  !< Grown (only when full).
   integer(int32)                  :: n       !< Columns.

   if (ctx%n_stack <= 0_int32) return
   if (.not. allocated(ctx%stack_sizes_in_begin)) allocate(ctx%stack_sizes_in_begin(UI_SS_COUNT, STACK_FIRST))
   n = size(ctx%stack_sizes_in_begin, 2, kind=int32)
   if (ctx%n_stack > n) then
      allocate(g(UI_SS_COUNT, max(2_int32 * n, ctx%n_stack)))
      g(:, 1:n) = ctx%stack_sizes_in_begin
      call move_alloc(g, ctx%stack_sizes_in_begin)
   endif
   ctx%stack_sizes_in_begin(:, ctx%n_stack) = ui_error_recovery_store_state(ctx)
   endsubroutine ui_error_recovery_store_begin

   subroutine ui_error_recovery_window_state(ctx, sizes)
   !< `ErrorRecoveryTryToRecoverWindowState`: the stacks brought back to `sizes` (`UI_SS_*`), each repair counted:
   !< groups ended, disabled blocks ended, colours popped, item flags popped, variables popped, fonts popped.
   type(ui_context), intent(inout) :: ctx                !< Context.
   integer(int32),   intent(in)    :: sizes(UI_SS_COUNT) !< Sizes to come back to.
   integer(int32)                  :: n                  !< Size before a repair.

   do while (ctx%n_groups > sizes(UI_SS_GROUPS))
      call ui_error_log(ctx, 'Missing EndGroup()')
      n = ctx%n_groups
      call ui_end_group(ctx)
      if (ctx%n_groups >= n) exit
   enddo
   do while (ctx%disabled_stack_size > sizes(UI_SS_DISABLED))
      call ui_error_log(ctx, 'Missing EndDisabled()')
      call ui_end_disabled(ctx)
   enddo
   do while (ctx%n_color_stack > sizes(UI_SS_COLORS))
      call ui_error_log(ctx, 'Missing PopStyleColor()')
      call ui_pop_style_color(ctx)
   enddo
   do while (ctx%n_item_flags > max(sizes(UI_SS_ITEM_FLAGS), 1_int32))
      call ui_error_log(ctx, 'Missing PopItemFlag()')
      call ui_pop_item_flag(ctx)
   enddo
   do while (ctx%n_var_stack > sizes(UI_SS_VARS))
      call ui_error_log(ctx, 'Missing PopStyleVar()')
      call ui_pop_style_var(ctx)
   enddo
   do while (ctx%n_font_stack > sizes(UI_SS_FONTS))
      call ui_error_log(ctx, 'Missing PopFont()')
      call ui_pop_font(ctx)
   enddo
   endsubroutine ui_error_recovery_window_state
   ! errors

   subroutine ui_error_log(ctx, msg)
   !< `ErrorLog(msg)` of `IM_ASSERT_USER_ERROR`: the error counted (`ctx%error_count`) and its message handed to the
   !< error callback when one is set (`g.ErrorCallback`: null context and user data, the message NUL-terminated in a
   !< buffer of this procedure, cut at `ERROR_MSG_LEN` bytes). No assertion (`IM_ASSERT` of a release build, whatever
   !< `ctx%config_error_recovery_enable_assert` says); no debug log, no tooltip.
   type(ui_context), intent(inout)       :: ctx  !< Context.
   character(len=*), intent(in)          :: msg  !< Dear ImGui's message.
   character(kind=c_char), target       :: buf(ERROR_MSG_LEN + 1) !< The message, NUL-terminated.
   type(c_ptr)                           :: p    !< Its address.
   procedure(error_callback_fn), pointer :: cb   !< The callback.
   integer                               :: n    !< Bytes.
   integer                               :: k    !< Byte.

   ctx%error_count = ctx%error_count + 1_int32
   if (.not. c_associated(ctx%error_callback)) return
   n = min(len(msg), ERROR_MSG_LEN)
   do k = 1, n
      buf(k) = msg(k:k)
   enddo
   buf(n + 1) = c_null_char
   ! the address of an array, taken apart: with `c_loc` of a `character(len=256)` scalar written in place as the
   ! VALUE argument of this call through a procedure pointer, nvfortran 26.9 passed the text's first byte (0x4D, 'M')
   p = c_loc(buf)
   call c_f_procpointer(ctx%error_callback, cb)
   call cb(c_null_ptr, c_null_ptr, p)
   endsubroutine ui_error_log
endmodule figure_ui_stack
