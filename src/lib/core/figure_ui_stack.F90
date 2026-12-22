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
integer(int32), parameter :: STYLE_VAR_COUNT = 45_int32 !< `ImGuiStyleVar_COUNT`.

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

interface
   module subroutine push_style_color_u32(ctx, idx, col)
   !< `PushStyleColor(idx, ImU32 col)`: the colour `idx` set to the packed colour (`ColorConvertU32ToFloat4`) until
   !< `ui_pop_style_color`.
   type(ui_context),   intent(inout) :: ctx !< Context.
   integer(int32),     intent(in)    :: idx !< Colour (`ImGuiCol_*`).
   integer(c_int32_t), intent(in)    :: col !< Packed colour (`IM_COL32`: R in the low byte).
   endsubroutine push_style_color_u32

   module subroutine push_style_color_vec4(ctx, idx, col)
   !< `PushStyleColor(idx, const ImVec4 &col)`: the colour `idx` set until `ui_pop_style_color`.
   type(ui_context), intent(inout) :: ctx    !< Context.
   integer(int32),   intent(in)    :: idx    !< Colour (`ImGuiCol_*`).
   real(c_float),    intent(in)    :: col(4) !< r, g, b, a.
   endsubroutine push_style_color_vec4

   module subroutine ui_pop_style_color(ctx, count)
   !< `PopStyleColor(count)`: the last `count` colours pushed (default 1) back to their values before; more pops than
   !< pushes is an error (counted), the pushes there are popped.
   type(ui_context), intent(inout)        :: ctx   !< Context.
   integer(int32),   intent(in), optional :: count !< Pops (default 1).
   endsubroutine ui_pop_style_color

   module pure function ui_style_var_field(idx) result(i)
   !< figure_ui_style's field index (`style_var_index`'s) of the `ImGuiStyleVar` `idx`; 0 if out of range.
   integer(int32), intent(in) :: idx !< `ImGuiStyleVar_*`.
   integer(int32)             :: i   !< Field index.
   endfunction ui_style_var_field

   module subroutine push_style_var_float(ctx, idx, val)
   !< `PushStyleVar(idx, float val)`: a one-number variable set until `ui_pop_style_var` (a pair's: an error, nothing
   !< pushed).
   type(ui_context), intent(inout) :: ctx  !< Context.
   integer(int32),   intent(in)    :: idx  !< Variable (`ImGuiStyleVar_*`).
   real(c_float),    intent(in)    :: val  !< Value.
   endsubroutine push_style_var_float

   module subroutine push_style_var_vec2(ctx, idx, val)
   !< `PushStyleVar(idx, const ImVec2 &val)`: a pair set until `ui_pop_style_var` (a number's: an error, nothing pushed).
   type(ui_context), intent(inout) :: ctx    !< Context.
   integer(int32),   intent(in)    :: idx    !< Variable (`ImGuiStyleVar_*`).
   real(c_float),    intent(in)    :: val(2) !< Value (x, y).
   endsubroutine push_style_var_vec2

   module subroutine ui_push_style_var_x(ctx, idx, val_x)
   !< `PushStyleVarX(idx, val_x)`: a pair's first component set until `ui_pop_style_var`.
   type(ui_context), intent(inout) :: ctx   !< Context.
   integer(int32),   intent(in)    :: idx   !< Variable (`ImGuiStyleVar_*`, a pair).
   real(c_float),    intent(in)    :: val_x !< x.
   endsubroutine ui_push_style_var_x

   module subroutine ui_push_style_var_y(ctx, idx, val_y)
   !< `PushStyleVarY(idx, val_y)`: a pair's second component set until `ui_pop_style_var`.
   type(ui_context), intent(inout) :: ctx   !< Context.
   integer(int32),   intent(in)    :: idx   !< Variable (`ImGuiStyleVar_*`, a pair).
   real(c_float),    intent(in)    :: val_y !< y.
   endsubroutine ui_push_style_var_y

   module subroutine ui_push_style_field(ctx, i, val)
   !< The style's field `i` (figure_ui_style's `style_var_index`: any field FIGURE's `ig_push_style_var` reaches by
   !< name, a number, a pair, a logical or an integer) set to `val` as `style_set_var` takes it, until
   !< `ui_pop_style_var` (figure_native.cpp's `fig_push_style_var` of Dear ImGui's style); an unknown field: an
   !< error, nothing pushed.
   type(ui_context), intent(inout) :: ctx    !< Context.
   integer(int32),   intent(in)    :: i      !< Field index.
   real(c_float),    intent(in)    :: val(2) !< Value(s) (`style_set_var`'s).
   endsubroutine ui_push_style_field

   module subroutine ui_pop_style_var(ctx, count)
   !< `PopStyleVar(count)`: the last `count` variables pushed (default 1) back to their values before; more pops than
   !< pushes is an error (counted), the pushes there are popped.
   type(ui_context), intent(inout)        :: ctx   !< Context.
   integer(int32),   intent(in), optional :: count !< Pops (default 1).
   endsubroutine ui_pop_style_var

   module pure function ui_font_size_base(ctx) result(s)
   !< The current font size before scaling (`g.FontSizeBase`): the style's `FontSizeBase`, or the context's size when
   !< that is not set (0, a context whose font was set by `ui_set_font` alone).
   type(ui_context), intent(in) :: ctx !< Context.
   real(c_float)                :: s   !< Size [pixels].
   endfunction ui_font_size_base

   module subroutine ui_push_font(ctx, font, size_base)
   !< `PushFont(font, font_size_base)`: texts measured and drawn with `font` (0: the current one) at `size_base`
   !< before scaling (0: the current size) until `ui_pop_font`; the font and its sizes before and after scaling kept.
   type(ui_context), intent(inout)        :: ctx       !< Context.
   integer(int32),   intent(in), optional :: font      !< Font (figure_ui_atlas handle; 0 or absent: the current).
   real(c_float),    intent(in), optional :: size_base !< Size before scaling [pixels] (0 or absent: the current).
   endsubroutine ui_push_font

   module subroutine ui_pop_font(ctx)
   !< `PopFont()`: the font and its sizes before the last `ui_push_font`; without a push, an error (counted).
   type(ui_context), intent(inout) :: ctx !< Context.
   endsubroutine ui_pop_font

   module pure function ui_error_recovery_store_state(ctx) result(sizes)
   !< `ErrorRecoveryStoreState`: the stacks' sizes now (`UI_SS_*` rows).
   type(ui_context), intent(in) :: ctx                !< Context.
   integer(int32)               :: sizes(UI_SS_COUNT) !< Sizes.
   endfunction ui_error_recovery_store_state

   module subroutine ui_error_recovery_store_begin(ctx)
   !< The stacks' sizes at the `Begin` of the window on top of the Begin stack, kept with it (`StackSizesInBegin`).
   type(ui_context), intent(inout) :: ctx     !< Context.
   endsubroutine ui_error_recovery_store_begin

   module subroutine ui_error_recovery_window_state(ctx, sizes)
   !< `ErrorRecoveryTryToRecoverWindowState`: the stacks brought back to `sizes` (`UI_SS_*`), each repair counted:
   !< groups ended, disabled blocks ended, colours popped, item flags popped, variables popped, fonts popped.
   type(ui_context), intent(inout) :: ctx                !< Context.
   integer(int32),   intent(in)    :: sizes(UI_SS_COUNT) !< Sizes to come back to.
   endsubroutine ui_error_recovery_window_state

   module subroutine ui_error_log(ctx, msg)
   !< `ErrorLog(msg)` of `IM_ASSERT_USER_ERROR`: the error counted (`ctx%error_count`) and its message handed to the
   !< error callback when one is set (`g.ErrorCallback`: null context and user data, the message NUL-terminated in a
   !< buffer of this procedure, cut at `ERROR_MSG_LEN` bytes). No assertion (`IM_ASSERT` of a release build, whatever
   !< `ctx%config_error_recovery_enable_assert` says); no debug log, no tooltip.
   type(ui_context), intent(inout)       :: ctx  !< Context.
   character(len=*), intent(in)          :: msg  !< Dear ImGui's message.
   endsubroutine ui_error_log
endinterface
endmodule figure_ui_stack
