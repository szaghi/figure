!< figure_core_state, implementation B's seam state: the one context the seam modules share, and the missing-piece stop.
module figure_core_state
!< figure_core_state, implementation B's seam state: the one context the seam modules share, and the missing-piece stop.
!<
!< szaghi/figure#15 G3 H9. Implementation A of the seam (src/paths/imgui/core/, src/paths/core_a/) is implicit-context,
!< as Dear ImGui (`GImGui`); implementation B's core (src/paths/fortran/core/) takes its context as an argument. This
!< module, part of B only (fortran/core/seam/; nothing outside it uses it, as A has no such module), holds what the B
!< seam modules share:
!<
!< - the context (`cs_ctx`, made by `core_context_create`, gone by `core_context_destroy`), the SDL3 platform back
!<   end of a window (`cs_sdl3`, `cs_window`: the back end is on), the frame's time step and text input (`cs_dt`,
!<   `cs_want_text_input`), the frame `ui_render` fills and its lists' windows (`cs_frame`, `cs_owners`: the
!<   renderers' frame through figure_core_render, the items' text through `core_items_frame_begin`), the draw target of
!<   the draw calls (`cs_layer`: figure_core's `CORE_LAYER_*`), the default font (`cs_font_default`: Dear ImGui's
!<   `io.FontDefault`), the C functions a headless or remote back end gives (clipboard, the links' opener, the error
!<   callback);
!< - the platform functions the context calls (`ctx%get_clipboard_text`, `ctx%set_clipboard_text`,
!<   `ctx%open_in_shell`, Fortran interfaces) over those C functions (`cs_clipboard_get`, `cs_clipboard_set`,
!<   `cs_shell_open`: the C function called with a null context and a NUL-terminated copy of the text);
!< - a font as the seam hands it out (`type(c_ptr)`, Dear ImGui's `ImFont*` on A): the atlas font's handle encoded in
!<   the pointer's bits (`core_font_ptr`, `core_font_index`), never dereferenced (the callers test it with
!<   `c_associated` and pass it back);
!< - `core_b_missing`, which a seam procedure B does not provide yet calls: the procedure named on the error unit, then
!<   the program stopped (a whole program on B runs until the first missing piece).
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_f_pointer, c_f_procpointer, c_funptr, &
                                        c_intptr_t, c_loc, c_null_char, c_null_funptr, c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : error_unit, int32, real32
use figure_render, only : render_frame
use figure_ui_context, only : ui_context
use figure_ui_sdl3, only : sdl3_backend

implicit none
private
public :: core_b_missing
public :: cs_ctx, cs_sdl3, cs_window, cs_frame, cs_owners, cs_dt, cs_want_text_input, cs_layer, cs_font_default
public :: cs_set_clipboard, cs_get_clipboard, cs_open_in_shell, cs_error_callback
public :: cs_clipboard_get, cs_clipboard_set, cs_shell_open
public :: core_font_ptr, core_font_index

type(ui_context),   allocatable, target, save :: cs_ctx                  !< The context (allocated: it exists).
type(sdl3_backend), target,              save :: cs_sdl3                 !< A window's platform back end.
logical,                                 save :: cs_window = .false.     !< The window's back end is on.
type(render_frame), target,              save :: cs_frame                !< The frame `ui_render` fills.
integer(int32),     allocatable,         save :: cs_owners(:)            !< Its lists' windows (0: background, -1:
                                                                         !< foreground), grown only.
real(real32),                            save :: cs_dt = 1.0_real32 / 60.0_real32 !< The next frame's time step [s].
logical,                                 save :: cs_want_text_input = .false. !< The last frame wanted text input.
integer(int32),                          save :: cs_layer = 1_int32     !< The draw target (`CORE_LAYER_*`).
integer(int32),                          save :: cs_font_default = 0_int32 !< The default font (0: the atlas' first).
type(c_funptr),                          save :: cs_set_clipboard = c_null_funptr  !< `void (*)(ctx, const char*)`.
type(c_funptr),                          save :: cs_get_clipboard = c_null_funptr  !< `const char *(*)(ctx)`.
type(c_funptr),                          save :: cs_open_in_shell = c_null_funptr  !< `bool (*)(ctx, const char*)`.
type(c_funptr),                          save :: cs_error_callback = c_null_funptr !< `void (*)(ctx, void*, const char*)`.

abstract interface
   subroutine c_set_clipboard_fn(ctx, text) bind(C)
   !< `Platform_SetClipboardTextFn`.
   import :: c_ptr
   implicit none
   type(c_ptr), value :: ctx  !< Context (null on B).
   type(c_ptr), value :: text !< Text, NUL-terminated.
   endsubroutine c_set_clipboard_fn

   function c_get_clipboard_fn(ctx) result(text) bind(C)
   !< `Platform_GetClipboardTextFn`. Its `const char*` result is read as an address-sized integer, not a
   !< `type(c_ptr)` (the same register on every C ABI FIGURE targets): nvfortran 26.9 reads a `type(c_ptr)` result of a
   !< `bind(C)` function called through a procedure pointer from the wrong place (an address on the stack, not the
   !< function's), while it calls the same function correctly by its name.
   import :: c_intptr_t, c_ptr
   implicit none
   type(c_ptr), value  :: ctx  !< Context (null on B).
   integer(c_intptr_t) :: text !< Text's address, NUL-terminated (0: none).
   endfunction c_get_clipboard_fn

   function c_open_in_shell_fn(ctx, url) result(opened) bind(C)
   !< `Platform_OpenInShellFn`.
   import :: c_bool, c_ptr
   implicit none
   type(c_ptr), value :: ctx    !< Context (null on B).
   type(c_ptr), value :: url    !< The link, NUL-terminated.
   logical(c_bool)    :: opened !< Opened.
   endfunction c_open_in_shell_fn
endinterface

contains
   subroutine core_b_missing(name)
   !< A seam procedure implementation B does not provide yet: `figure: B seam: NAME not ported` (NAME the procedure) on
   !< the error unit, then the program stopped.
   character(len=*), intent(in) :: name !< The procedure.

   write(error_unit, '(A)') 'figure: B seam: '//name//' not ported'
   flush(error_unit)
   error stop
   endsubroutine core_b_missing

   ! ---- the platform functions over the C ones --------------------------------------------------------------------------
   subroutine cs_clipboard_get(text, has_text)
   !< `ctx%get_clipboard_text` over `cs_get_clipboard`: its text up to its NUL; none without the function or a text.
   character(len=:), allocatable, intent(out) :: text     !< Text.
   logical,                       intent(out) :: has_text !< A text was read.
   procedure(c_get_clipboard_fn), pointer     :: fn       !< The C function.
   type(c_ptr)                                :: p        !< Its text.

   has_text = .false.
   text = ''
   if (.not. c_associated(cs_get_clipboard)) return
   call c_f_procpointer(cs_get_clipboard, fn)
   p = transfer(fn(c_null_ptr), c_null_ptr)
   if (.not. c_associated(p)) return
   call c_text(p, text)
   has_text = .true.
   endsubroutine cs_clipboard_get

   subroutine cs_clipboard_set(text)
   !< `ctx%set_clipboard_text` over `cs_set_clipboard`: the text given NUL-terminated.
   character(len=*), intent(in)                 :: text !< Text (UTF-8).
   procedure(c_set_clipboard_fn), pointer       :: fn   !< The C function.
   character(kind=c_char), allocatable, target  :: z(:) !< The text, NUL-terminated.

   if (.not. c_associated(cs_set_clipboard)) return
   call c_f_procpointer(cs_set_clipboard, fn)
   call z_text(text, z)
   call fn(c_null_ptr, c_loc_z(z))
   endsubroutine cs_clipboard_set

   function cs_shell_open(url) result(opened)
   !< `ctx%open_in_shell` over `cs_open_in_shell`: the link given NUL-terminated; false without the function.
   character(len=*), intent(in)                 :: url    !< Path or URL (UTF-8).
   logical                                      :: opened !< Opened.
   procedure(c_open_in_shell_fn), pointer       :: fn     !< The C function.
   character(kind=c_char), allocatable, target  :: z(:)   !< The link, NUL-terminated.

   opened = .false.
   if (.not. c_associated(cs_open_in_shell)) return
   call c_f_procpointer(cs_open_in_shell, fn)
   call z_text(url, z)
   opened = logical(fn(c_null_ptr, c_loc_z(z)))
   endfunction cs_shell_open

   ! ---- fonts as the seam hands them out --------------------------------------------------------------------------------
   pure function core_font_ptr(f) result(font)
   !< The seam's font (A's `ImFont*`) for atlas font `f`: its handle in the pointer's bits; null for 0.
   integer(int32), intent(in) :: f    !< Font (figure_ui_atlas handle, 0: none).
   type(c_ptr)                :: font !< The seam's font.

   font = transfer(int(max(f, 0_int32), c_intptr_t), c_null_ptr)
   endfunction core_font_ptr

   pure function core_font_index(font) result(f)
   !< The atlas font a seam's font stands for (`core_font_ptr`'s inverse; 0 for null).
   type(c_ptr), intent(in) :: font !< The seam's font.
   integer(int32)          :: f    !< Font (figure_ui_atlas handle, 0: none).

   f = int(transfer(font, 0_c_intptr_t), int32)
   endfunction core_font_index

   ! ---- private ---------------------------------------------------------------------------------------------------------
   subroutine c_text(p, text)
   !< A NUL-terminated C text copied.
   type(c_ptr),                   intent(in)  :: p       !< The text.
   character(len=:), allocatable, intent(out) :: text    !< Its copy.
   character(kind=c_char), pointer            :: c(:)    !< Its bytes.
   integer                                    :: n, k    !< Length, byte.

   call c_f_pointer(p, c, [huge(0)])
   n = 0
   do while (c(n + 1) /= c_null_char)
      n = n + 1
   enddo
   allocate(character(len=n) :: text)
   do k = 1, n
      text(k:k) = c(k)
   enddo
   endsubroutine c_text

   subroutine z_text(text, z)
   !< A text as C bytes, NUL-terminated.
   character(len=*),                    intent(in)  :: text !< Text.
   character(kind=c_char), allocatable, intent(out) :: z(:) !< Its bytes and a NUL.
   integer                                          :: k    !< Byte.

   allocate(z(len(text) + 1))
   do k = 1, len(text)
      z(k) = text(k:k)
   enddo
   z(len(text) + 1) = c_null_char
   endsubroutine z_text

   function c_loc_z(z) result(p)
   !< The address of a NUL-terminated text's bytes.
   character(kind=c_char), intent(in), target :: z(:) !< Bytes.
   type(c_ptr)                                :: p    !< Address.

   p = c_loc(z(1))
   endfunction c_loc_z
endmodule figure_core_state
