!< figure_ui_sdl3, the SDL3 platform backend of the core: SDL3's events and window state into the input queue.
module figure_ui_sdl3
!< figure_ui_sdl3, the SDL3 platform backend of the core: SDL3's events and window state into the input queue.
!<
!< szaghi/figure#15 P17, Implementation B of the core. What Dear ImGui's SDL3 backend (imgui_impl_sdl3.cpp,
!< single viewport) does for Dear ImGui's IO, done for an `io_state` (figure_ui_io), so that a Fortran window loop
!< can feed the core from SDL3 directly:
!<
!< - `sdl3_process_event(bd, io, event, frame_count)` is `ImGui_ImplSDL3_ProcessEvent`: an `SDL_Event` (the C union,
!<   `sdl3_event`, read through bind(C) types laid out as SDL 3.4's headers: `sdl3_mouse_motion_event`,
!<   `sdl3_mouse_wheel_event`, `sdl3_mouse_button_event`, `sdl3_text_input_event`, `sdl3_keyboard_event`,
!<   `sdl3_window_event`) queued as the backend queues it: a move with its mouse source (touch for
!<   `SDL_TOUCH_MOUSEID`), a wheel with the horizontal sign flipped (SDL's x positive to the right, Dear ImGui's
!<   negative), a button (SDL's 1 left, 2 middle, 3 right, 4 and 5 extra, as 0, 2, 1, 3, 4; others not used), text
!<   as UTF-8 characters, a key with the four modifiers first (`ImGuiMod_Ctrl`, ... from `SDL_KMOD_*`) and its
!<   `ImGuiKey` (`sdl3_key_to_imgui`), the focus gained or lost, the mouse entering or leaving the window (the leave
!<   applied at the next new frame, as the backend delays it); an event of another window is not used (false);
!< - `sdl3_new_frame(bd, io, frame, frame_count, display_size, fb_scale, dt)` is `ImGui_ImplSDL3_NewFrame`'s part
!<   that reaches the IO: the display size and the framebuffer scale (0 by 0 when minimized; macOS: the display scale),
!<   the frame's time from the performance counter (`(float)((double)(now - then) / (double)frequency)`, 1/60 at the
!<   first frame, a counter that did not advance taken as one tick), the mouse leaving the window (no mouse) when no
!<   button is down, the mouse position from the global mouse state when the window has the keyboard focus but not
!<   the mouse (drivers that have a global mouse state: windows, cocoa, x11, DIVE, VMAN; no button down, not in
!<   relative mode), and the mouse capture wanted (`bd%capture_mouse`); `frame` is the window's state that frame, an
!<   `sdl3_frame_input` (`sdl3_query_frame` reads it from SDL);
!< - `sdl3_end_frame(bd)` is the backend's part of `EndFrame`: the window's requests (close, move, resize: `bd%request_*`,
!<   the main viewport's `PlatformRequest*`, set by its events) cleared as `UpdateViewportsEndFrame` clears them;
!< - `sdl3_mouse_cursor(bd, cursor, draw_cursor, no_cursor_change, hide, set_cursor)` is
!<   `ImGui_ImplSDL3_UpdateMouseCursor`'s decision: the OS cursor hidden when the core draws it or wants none, else
!<   shown, set when its shape changes (`sdl3_update_mouse_cursor` applies it through SDL);
!< - `sdl3_init(bd, window_id, frequency, video_driver)` is `ImGui_ImplSDL3_Init`'s state, `sdl3_init_for_window`
!<   the same read from an SDL window (and the system cursors created), `sdl3_shutdown` frees the cursors;
!< - the clipboard and the IME (P20): `sdl3_get_clipboard_text` and `sdl3_set_clipboard_text` are the backend's
!<   clipboard functions (`SDL_GetClipboardText`, `SDL_SetClipboardText`), shaped as the core's platform functions
!<   (`ctx%get_clipboard_text`, `ctx%set_clipboard_text`); `sdl3_set_ime_data` takes the core's IME data when its
!<   `EndFrame` found it changed (`ctx%ime_changed`, the backend's `PlatformSetImeData`), `sdl3_update_ime` applies it
!<   (`ImGui_ImplSDL3_UpdateIme`, called then and at each new frame: the text input stopped on a window that lost the
!<   keyboard or when none is wanted, the input area set at the cursor, `SDL_StartTextInput`), its decisions taken by
!<   `sdl3_ime_plan` without SDL. The backend handles no composition event (`SDL_EVENT_TEXT_EDITING`): neither does
!<   this.
!<
!< The arithmetic is the backend's in `real(c_float)` (the move floored by figure_ui_io, the scale a `float` ratio,
!< the time step through `double`): fed the same events and counter, the IO equals Dear ImGui's bit for bit. Not here,
!< as off the single-viewport path or not IO: multi-viewports (window positions added to moves, hovered viewports,
!< platform windows, the windows destroyed last frame), monitors and gamepads (their events only flag an update:
!< `want_update_monitors`, `want_update_gamepads_list`, cleared by the new frame as the backend's updates clear them),
!< `WantSetMousePos` (figure_ui_io has none), the native key data (unused by Dear ImGui 1.93). The performance counter
!< is taken as signed 64-bit (SDL's is unsigned: equal below 2**63 ticks). SDL calls are only in
!< `sdl3_init_for_window`, `sdl3_shutdown`, `sdl3_query_frame`, `sdl3_update_mouse_cursor`, the clipboard's functions
!< and `sdl3_update_ime`; the rest is plain Fortran. Nothing allocates per event or frame (the text buffer grows by
!< doubling and is kept; a clipboard read allocates its text).
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_f_pointer, c_float, c_int, c_int8_t, &
                                        c_int16_t, c_int32_t, c_int64_t, c_null_char, c_null_ptr, c_ptr, c_size_t
use, intrinsic :: iso_fortran_env, only : int32, int64, real64
use figure_cimgui_enums, only : ImGuiKey_None, ImGuiKey_Tab, ImGuiKey_LeftArrow, ImGuiKey_RightArrow, ImGuiKey_UpArrow, &
                                ImGuiKey_DownArrow, ImGuiKey_PageUp, ImGuiKey_PageDown, ImGuiKey_Home, ImGuiKey_End,    &
                                ImGuiKey_Insert, ImGuiKey_Delete, ImGuiKey_Backspace, ImGuiKey_Space, ImGuiKey_Enter,   &
                                ImGuiKey_Escape, ImGuiKey_Comma, ImGuiKey_Period, ImGuiKey_Semicolon, ImGuiKey_CapsLock, &
                                ImGuiKey_ScrollLock, ImGuiKey_NumLock, ImGuiKey_PrintScreen, ImGuiKey_Pause,           &
                                ImGuiKey_LeftCtrl, ImGuiKey_LeftShift, ImGuiKey_LeftAlt, ImGuiKey_LeftSuper,           &
                                ImGuiKey_RightCtrl, ImGuiKey_RightShift, ImGuiKey_RightAlt, ImGuiKey_RightSuper,       &
                                ImGuiKey_Menu, ImGuiKey_0, ImGuiKey_A, ImGuiKey_F1, ImGuiKey_F13, ImGuiKey_AppBack,    &
                                ImGuiKey_AppForward, ImGuiKey_Keypad0, ImGuiKey_Keypad1, ImGuiKey_KeypadDecimal,       &
                                ImGuiKey_KeypadDivide, ImGuiKey_KeypadMultiply, ImGuiKey_KeypadSubtract,               &
                                ImGuiKey_KeypadAdd, ImGuiKey_KeypadEnter, ImGuiKey_KeypadEqual, ImGuiKey_GraveAccent,  &
                                ImGuiKey_Minus, ImGuiKey_Equal, ImGuiKey_LeftBracket, ImGuiKey_RightBracket,           &
                                ImGuiKey_Oem102, ImGuiKey_Backslash, ImGuiKey_Apostrophe, ImGuiKey_Slash,              &
                                ImGuiMod_Ctrl, ImGuiMod_Shift, ImGuiMod_Alt, ImGuiMod_Super, ImGuiMouseCursor_None,    &
                                ImGuiMouseCursor_Arrow, ImGuiMouseCursor_COUNT
use figure_ui_io, only : io_state, io_add_chars_utf8, io_add_focus, io_add_key, io_add_mouse_button, io_add_mouse_pos, &
                         io_add_mouse_source, io_add_mouse_wheel, IO_MOUSE_BUTTONS, IO_MOUSE_SOURCE_MOUSE,           &
                         IO_MOUSE_SOURCE_TOUCH

implicit none
private
public :: sdl3_event, sdl3_window_event, sdl3_keyboard_event, sdl3_text_input_event, sdl3_mouse_motion_event
public :: sdl3_mouse_button_event, sdl3_mouse_wheel_event, sdl3_backend, sdl3_frame_input
public :: sdl3_init, sdl3_init_for_window, sdl3_shutdown, sdl3_process_event, sdl3_new_frame, sdl3_end_frame
public :: sdl3_query_frame
public :: sdl3_mouse_cursor, sdl3_update_mouse_cursor, sdl3_key_to_imgui
public :: sdl3_get_clipboard_text, sdl3_set_clipboard_text, sdl3_set_ime_data, sdl3_ime_plan, sdl3_update_ime
public :: SDL3_EVENT_MOUSE_MOTION, SDL3_EVENT_MOUSE_BUTTON_DOWN, SDL3_EVENT_MOUSE_BUTTON_UP, SDL3_EVENT_MOUSE_WHEEL
public :: SDL3_EVENT_KEY_DOWN, SDL3_EVENT_KEY_UP, SDL3_EVENT_TEXT_EDITING, SDL3_EVENT_TEXT_INPUT
public :: SDL3_EVENT_DISPLAY_ORIENTATION, SDL3_EVENT_DISPLAY_ADDED, SDL3_EVENT_DISPLAY_REMOVED, SDL3_EVENT_DISPLAY_MOVED
public :: SDL3_EVENT_DISPLAY_CONTENT_SCALE_CHANGED, SDL3_EVENT_DISPLAY_USABLE_BOUNDS_CHANGED
public :: SDL3_EVENT_WINDOW_MOVED, SDL3_EVENT_WINDOW_RESIZED, SDL3_EVENT_WINDOW_MOUSE_ENTER
public :: SDL3_EVENT_WINDOW_MOUSE_LEAVE, SDL3_EVENT_WINDOW_FOCUS_GAINED, SDL3_EVENT_WINDOW_FOCUS_LOST
public :: SDL3_EVENT_WINDOW_CLOSE_REQUESTED, SDL3_EVENT_GAMEPAD_ADDED, SDL3_EVENT_GAMEPAD_REMOVED, SDL3_EVENT_QUIT
public :: SDL3_TOUCH_MOUSEID, SDL3_KMOD_LSHIFT, SDL3_KMOD_RSHIFT, SDL3_KMOD_LCTRL, SDL3_KMOD_RCTRL, SDL3_KMOD_LALT
public :: SDL3_KMOD_RALT, SDL3_KMOD_LGUI, SDL3_KMOD_RGUI, SDL3_KEYCODE_EXTENDED
public :: SDL3_CAPTURE_ENABLED, SDL3_CAPTURE_ENABLED_AFTER_DRAG, SDL3_CAPTURE_DISABLED

! SDL_EventType (SDL_events.h, SDL 3.4)
integer(int32), parameter :: SDL3_EVENT_QUIT = 256_int32                          !< SDL_EVENT_QUIT.
integer(int32), parameter :: SDL3_EVENT_DISPLAY_ORIENTATION = 337_int32           !< SDL_EVENT_DISPLAY_ORIENTATION.
integer(int32), parameter :: SDL3_EVENT_DISPLAY_ADDED = 338_int32                 !< SDL_EVENT_DISPLAY_ADDED.
integer(int32), parameter :: SDL3_EVENT_DISPLAY_REMOVED = 339_int32               !< SDL_EVENT_DISPLAY_REMOVED.
integer(int32), parameter :: SDL3_EVENT_DISPLAY_MOVED = 340_int32                 !< SDL_EVENT_DISPLAY_MOVED.
integer(int32), parameter :: SDL3_EVENT_DISPLAY_CONTENT_SCALE_CHANGED = 343_int32 !< SDL_EVENT_DISPLAY_CONTENT_SCALE_CHANGED.
integer(int32), parameter :: SDL3_EVENT_DISPLAY_USABLE_BOUNDS_CHANGED = 344_int32 !< SDL_EVENT_DISPLAY_USABLE_BOUNDS_CHANGED.
integer(int32), parameter :: SDL3_EVENT_WINDOW_MOVED = 517_int32                  !< SDL_EVENT_WINDOW_MOVED.
integer(int32), parameter :: SDL3_EVENT_WINDOW_RESIZED = 518_int32                !< SDL_EVENT_WINDOW_RESIZED.
integer(int32), parameter :: SDL3_EVENT_WINDOW_MOUSE_ENTER = 524_int32            !< SDL_EVENT_WINDOW_MOUSE_ENTER.
integer(int32), parameter :: SDL3_EVENT_WINDOW_MOUSE_LEAVE = 525_int32            !< SDL_EVENT_WINDOW_MOUSE_LEAVE.
integer(int32), parameter :: SDL3_EVENT_WINDOW_FOCUS_GAINED = 526_int32           !< SDL_EVENT_WINDOW_FOCUS_GAINED.
integer(int32), parameter :: SDL3_EVENT_WINDOW_FOCUS_LOST = 527_int32             !< SDL_EVENT_WINDOW_FOCUS_LOST.
integer(int32), parameter :: SDL3_EVENT_WINDOW_CLOSE_REQUESTED = 528_int32        !< SDL_EVENT_WINDOW_CLOSE_REQUESTED.
integer(int32), parameter :: SDL3_EVENT_KEY_DOWN = 768_int32                      !< SDL_EVENT_KEY_DOWN.
integer(int32), parameter :: SDL3_EVENT_KEY_UP = 769_int32                        !< SDL_EVENT_KEY_UP.
integer(int32), parameter :: SDL3_EVENT_TEXT_EDITING = 770_int32                  !< SDL_EVENT_TEXT_EDITING.
integer(int32), parameter :: SDL3_EVENT_TEXT_INPUT = 771_int32                    !< SDL_EVENT_TEXT_INPUT.
integer(int32), parameter :: SDL3_EVENT_MOUSE_MOTION = 1024_int32                 !< SDL_EVENT_MOUSE_MOTION.
integer(int32), parameter :: SDL3_EVENT_MOUSE_BUTTON_DOWN = 1025_int32            !< SDL_EVENT_MOUSE_BUTTON_DOWN.
integer(int32), parameter :: SDL3_EVENT_MOUSE_BUTTON_UP = 1026_int32              !< SDL_EVENT_MOUSE_BUTTON_UP.
integer(int32), parameter :: SDL3_EVENT_MOUSE_WHEEL = 1027_int32                  !< SDL_EVENT_MOUSE_WHEEL.
integer(int32), parameter :: SDL3_EVENT_GAMEPAD_ADDED = 1619_int32                !< SDL_EVENT_GAMEPAD_ADDED.
integer(int32), parameter :: SDL3_EVENT_GAMEPAD_REMOVED = 1620_int32              !< SDL_EVENT_GAMEPAD_REMOVED.
! SDL_MouseID, SDL_Keymod, SDL_Keycode, SDL_WindowFlags
integer(int32), parameter :: SDL3_TOUCH_MOUSEID = -1_int32       !< SDL_TOUCH_MOUSEID, (Uint32)-1.
integer(int32), parameter :: SDL3_KMOD_LSHIFT = 1_int32          !< SDL_KMOD_LSHIFT.
integer(int32), parameter :: SDL3_KMOD_RSHIFT = 2_int32          !< SDL_KMOD_RSHIFT.
integer(int32), parameter :: SDL3_KMOD_LCTRL = 64_int32          !< SDL_KMOD_LCTRL.
integer(int32), parameter :: SDL3_KMOD_RCTRL = 128_int32         !< SDL_KMOD_RCTRL.
integer(int32), parameter :: SDL3_KMOD_LALT = 256_int32          !< SDL_KMOD_LALT.
integer(int32), parameter :: SDL3_KMOD_RALT = 512_int32          !< SDL_KMOD_RALT.
integer(int32), parameter :: SDL3_KMOD_LGUI = 1024_int32         !< SDL_KMOD_LGUI.
integer(int32), parameter :: SDL3_KMOD_RGUI = 2048_int32         !< SDL_KMOD_RGUI.
integer(int32), parameter :: SDL3_KEYCODE_EXTENDED = 1073741824_int32 !< SDLK_SCANCODE_MASK: a key without a character
                                                                      !< is this plus its scancode (SDL_SCANCODE_TO_KEYCODE).
integer(int32), parameter :: KMOD_CTRL = 192_int32               !< SDL_KMOD_CTRL.
integer(int32), parameter :: KMOD_SHIFT = 3_int32                !< SDL_KMOD_SHIFT.
integer(int32), parameter :: KMOD_ALT = 768_int32                !< SDL_KMOD_ALT.
integer(int32), parameter :: KMOD_GUI = 3072_int32               !< SDL_KMOD_GUI.
integer(int64), parameter :: WINDOW_MINIMIZED = 64_int64         !< SDL_WINDOW_MINIMIZED.
integer(int32), parameter :: SYSTEM_CURSOR(0:ImGuiMouseCursor_COUNT - 1) = [0_int32, 1_int32, 9_int32, 8_int32,    &
                                                                             7_int32, 6_int32, 5_int32, 11_int32, &
                                                                             2_int32, 4_int32, 10_int32]
                                                                 !< SDL_SystemCursor of each ImGuiMouseCursor (the
                                                                 !< backend's: default, text, move, ns, ew, nesw, nwse,
                                                                 !< pointer, wait, progress, not allowed).
! ImGui_ImplSDL3_MouseCaptureMode
integer(int32), parameter :: SDL3_CAPTURE_ENABLED = 0_int32            !< ImGui_ImplSDL3_MouseCaptureMode_Enabled.
integer(int32), parameter :: SDL3_CAPTURE_ENABLED_AFTER_DRAG = 1_int32 !< ImGui_ImplSDL3_MouseCaptureMode_EnabledAfterDrag.
integer(int32), parameter :: SDL3_CAPTURE_DISABLED = 2_int32           !< ImGui_ImplSDL3_MouseCaptureMode_Disabled.
real(c_float),  parameter :: FLT_MAX = huge(1.0_c_float)               !< FLT_MAX.

type, bind(C) :: sdl3_event
   !< `SDL_Event` (128 bytes, 8-byte aligned): its common head (`SDL_CommonEvent`) and the rest of the union.
   integer(c_int32_t) :: type          !< Event type (`SDL_EventType`, Uint32).
   integer(c_int32_t) :: reserved      !< Reserved.
   integer(c_int64_t) :: timestamp     !< Time [ns] (Uint64).
   integer(c_int64_t) :: padding(14)   !< The rest of the union.
endtype sdl3_event

type, bind(C) :: sdl3_window_event
   !< `SDL_WindowEvent` (event.window).
   integer(c_int32_t) :: type          !< Event type.
   integer(c_int32_t) :: reserved      !< Reserved.
   integer(c_int64_t) :: timestamp     !< Time [ns].
   integer(c_int32_t) :: window_id     !< windowID.
   integer(c_int32_t) :: data1         !< data1.
   integer(c_int32_t) :: data2         !< data2.
endtype sdl3_window_event

type, bind(C) :: sdl3_keyboard_event
   !< `SDL_KeyboardEvent` (event.key).
   integer(c_int32_t) :: type          !< Event type.
   integer(c_int32_t) :: reserved      !< Reserved.
   integer(c_int64_t) :: timestamp     !< Time [ns].
   integer(c_int32_t) :: window_id     !< windowID.
   integer(c_int32_t) :: which         !< Keyboard (SDL_KeyboardID).
   integer(c_int32_t) :: scancode      !< SDL_Scancode.
   integer(c_int32_t) :: key           !< SDL_Keycode (Uint32).
   integer(c_int16_t) :: mod           !< SDL_Keymod (Uint16).
   integer(c_int16_t) :: raw           !< Platform scancode (Uint16).
   logical(c_bool)    :: down          !< Pressed.
   logical(c_bool)    :: repeat        !< A key repeat.
endtype sdl3_keyboard_event

type, bind(C) :: sdl3_text_input_event
   !< `SDL_TextInputEvent` (event.text).
   integer(c_int32_t) :: type          !< Event type.
   integer(c_int32_t) :: reserved      !< Reserved.
   integer(c_int64_t) :: timestamp     !< Time [ns].
   integer(c_int32_t) :: window_id     !< windowID.
   type(c_ptr)        :: text          !< UTF-8 text, NUL-terminated (`const char*`).
endtype sdl3_text_input_event

type, bind(C) :: sdl3_mouse_motion_event
   !< `SDL_MouseMotionEvent` (event.motion).
   integer(c_int32_t) :: type          !< Event type.
   integer(c_int32_t) :: reserved      !< Reserved.
   integer(c_int64_t) :: timestamp     !< Time [ns].
   integer(c_int32_t) :: window_id     !< windowID.
   integer(c_int32_t) :: which         !< Mouse (SDL_MouseID; SDL_TOUCH_MOUSEID for a touch).
   integer(c_int32_t) :: state         !< Buttons down (SDL_MouseButtonFlags).
   real(c_float)      :: x             !< Abscissa in the window [pixels].
   real(c_float)      :: y             !< Ordinate in the window [pixels].
   real(c_float)      :: xrel          !< Relative abscissa motion.
   real(c_float)      :: yrel          !< Relative ordinate motion.
endtype sdl3_mouse_motion_event

type, bind(C) :: sdl3_mouse_button_event
   !< `SDL_MouseButtonEvent` (event.button).
   integer(c_int32_t) :: type          !< Event type.
   integer(c_int32_t) :: reserved      !< Reserved.
   integer(c_int64_t) :: timestamp     !< Time [ns].
   integer(c_int32_t) :: window_id     !< windowID.
   integer(c_int32_t) :: which         !< Mouse (SDL_MouseID).
   integer(c_int8_t)  :: button        !< Button (Uint8: 1 left, 2 middle, 3 right, 4 and 5 extra).
   logical(c_bool)    :: down          !< Pressed.
   integer(c_int8_t)  :: clicks        !< Clicks (Uint8).
   integer(c_int8_t)  :: padding       !< Padding.
   real(c_float)      :: x             !< Abscissa in the window [pixels].
   real(c_float)      :: y             !< Ordinate in the window [pixels].
endtype sdl3_mouse_button_event

type, bind(C) :: sdl3_mouse_wheel_event
   !< `SDL_MouseWheelEvent` (event.wheel).
   integer(c_int32_t) :: type          !< Event type.
   integer(c_int32_t) :: reserved      !< Reserved.
   integer(c_int64_t) :: timestamp     !< Time [ns].
   integer(c_int32_t) :: window_id     !< windowID.
   integer(c_int32_t) :: which         !< Mouse (SDL_MouseID).
   real(c_float)      :: x             !< Horizontal amount, positive to the right.
   real(c_float)      :: y             !< Vertical amount, positive away from the user.
   integer(c_int32_t) :: direction     !< SDL_MouseWheelDirection.
   real(c_float)      :: mouse_x       !< Abscissa in the window [pixels].
   real(c_float)      :: mouse_y       !< Ordinate in the window [pixels].
   integer(c_int32_t) :: integer_x     !< Horizontal amount in whole ticks.
   integer(c_int32_t) :: integer_y     !< Vertical amount in whole ticks.
endtype sdl3_mouse_wheel_event

type :: sdl3_backend
   !< The backend's state (`ImGui_ImplSDL3_Data`, its single-viewport input part).
   type(c_ptr)    :: window = c_null_ptr                        !< SDL window (`SDL_Window*`), when known.
   integer(int32) :: window_id = 0_int32                        !< Its ID (WindowID): events of others not used.
   integer(int64) :: time = 0_int64                             !< Performance counter at the last frame (Time).
   integer(int64) :: frequency = 1_int64                        !< Performance counter's ticks per second.
   integer(int32) :: mouse_window_id = 0_int32                  !< Window under the mouse (MouseWindowID).
   integer(int32) :: mouse_buttons_down = 0_int32               !< Bits of the buttons down (MouseButtonsDown).
   integer(int32) :: mouse_pending_leave_frame = 0_int32        !< Frame the leave is due (MousePendingLeaveFrame).
   logical        :: mouse_can_use_global_state = .false.       !< The driver has a global mouse state.
   integer(int32) :: mouse_capture_mode = SDL3_CAPTURE_DISABLED !< MouseCaptureMode (`SDL3_CAPTURE_*`).
   integer(int32) :: capture_mouse = -1_int32                   !< Capture wanted by the last new frame: 1 capture, 0
                                                                !< release, -1 none (SDL_CaptureMouse not called).
   logical        :: want_update_monitors = .false.             !< A display event came (WantUpdateMonitors).
   logical        :: want_update_gamepads_list = .false.        !< A gamepad came or went (WantUpdateGamepadsList).
   logical        :: request_close = .false.                    !< The window asked to close this frame
                                                                !< (PlatformRequestClose; cleared by `sdl3_end_frame`).
   logical        :: request_move = .false.                     !< The window moved this frame (PlatformRequestMove).
   logical        :: request_resize = .false.                   !< The window was resized this frame
                                                                !< (PlatformRequestResize).
   logical        :: cursor_created(0:ImGuiMouseCursor_COUNT - 1) = .false. !< Each cursor's SDL cursor exists.
   type(c_ptr)    :: cursors(0:ImGuiMouseCursor_COUNT - 1) = c_null_ptr !< The SDL cursors (MouseCursors), when made
                                                                !< by `sdl3_init_for_window`.
   integer(int32) :: last_cursor = -1_int32                     !< Cursor last set (MouseLastCursor; -1 none).
   character(len=:), allocatable :: text                        !< UTF-8 text of the last text event (scratch).
   ! the IME (P20: `ImeData`, `ImeWindow`, `ImeDirty`)
   type(c_ptr)    :: ime_window = c_null_ptr                    !< The window text input was started on (ImeWindow).
   logical        :: ime_dirty = .false.                        !< New IME data to apply (ImeDirty).
   logical        :: ime_want_visible = .false.                 !< ImeData.WantVisible.
   logical        :: ime_want_text_input = .false.              !< ImeData.WantTextInput.
   real(c_float)  :: ime_input_pos(2) = 0.0_c_float             !< ImeData.InputPos [pixels].
   real(c_float)  :: ime_input_line_height = 0.0_c_float        !< ImeData.InputLineHeight [pixels].
endtype sdl3_backend

type :: sdl3_frame_input
   !< The window's state at a new frame, as `ImGui_ImplSDL3_NewFrame` reads it from SDL.
   integer(int32) :: window_size(2) = 0_int32          !< SDL_GetWindowSize [points].
   integer(int32) :: pixel_size(2) = 0_int32           !< SDL_GetWindowSizeInPixels [pixels].
   logical        :: minimized = .false.               !< SDL_WINDOW_MINIMIZED set.
   real(c_float)  :: display_scale = 1.0_c_float       !< SDL_GetWindowDisplayScale (macOS's framebuffer scale).
   integer(int64) :: counter = 0_int64                 !< SDL_GetPerformanceCounter.
   logical        :: app_focused = .false.             !< The window has the keyboard focus (SDL_GetKeyboardFocus).
   logical        :: mouse_hovered = .false.           !< A window has the mouse (SDL_GetMouseFocus not null).
   logical        :: relative_mouse_mode = .false.     !< SDL_GetWindowRelativeMouseMode.
   real(c_float)  :: global_mouse(2) = 0.0_c_float     !< SDL_GetGlobalMouseState [pixels], when it is read.
   integer(int32) :: window_pos(2) = 0_int32           !< SDL_GetWindowPosition [pixels], when it is read.
endtype sdl3_frame_input

interface
   function SDL_GetWindowID(window) result(id) bind(C, name='SDL_GetWindowID')
   !< SDL_GetWindowID, SDL_video.h.
   import :: c_int32_t, c_ptr
   implicit none
   type(c_ptr), value :: window !< C `SDL_Window*`.
   integer(c_int32_t) :: id     !< C `SDL_WindowID`.
   endfunction SDL_GetWindowID

   function SDL_GetWindowFlags(window) result(flags) bind(C, name='SDL_GetWindowFlags')
   !< SDL_GetWindowFlags, SDL_video.h.
   import :: c_int64_t, c_ptr
   implicit none
   type(c_ptr), value :: window !< C `SDL_Window*`.
   integer(c_int64_t) :: flags  !< C `SDL_WindowFlags`.
   endfunction SDL_GetWindowFlags

   function SDL_GetWindowSize(window, w, h) result(ok) bind(C, name='SDL_GetWindowSize')
   !< SDL_GetWindowSize, SDL_video.h.
   import :: c_bool, c_int, c_ptr
   implicit none
   type(c_ptr),    value :: window !< C `SDL_Window*`.
   integer(c_int)        :: w      !< C `int*`.
   integer(c_int)        :: h      !< C `int*`.
   logical(c_bool)       :: ok     !< C `bool`.
   endfunction SDL_GetWindowSize

   function SDL_GetWindowSizeInPixels(window, w, h) result(ok) bind(C, name='SDL_GetWindowSizeInPixels')
   !< SDL_GetWindowSizeInPixels, SDL_video.h.
   import :: c_bool, c_int, c_ptr
   implicit none
   type(c_ptr),    value :: window !< C `SDL_Window*`.
   integer(c_int)        :: w      !< C `int*`.
   integer(c_int)        :: h      !< C `int*`.
   logical(c_bool)       :: ok     !< C `bool`.
   endfunction SDL_GetWindowSizeInPixels

   function SDL_GetWindowPosition(window, x, y) result(ok) bind(C, name='SDL_GetWindowPosition')
   !< SDL_GetWindowPosition, SDL_video.h.
   import :: c_bool, c_int, c_ptr
   implicit none
   type(c_ptr),    value :: window !< C `SDL_Window*`.
   integer(c_int)        :: x      !< C `int*`.
   integer(c_int)        :: y      !< C `int*`.
   logical(c_bool)       :: ok     !< C `bool`.
   endfunction SDL_GetWindowPosition

   function SDL_GetWindowDisplayScale(window) result(scale) bind(C, name='SDL_GetWindowDisplayScale')
   !< SDL_GetWindowDisplayScale, SDL_video.h.
   import :: c_float, c_ptr
   implicit none
   type(c_ptr), value :: window !< C `SDL_Window*`.
   real(c_float)      :: scale  !< C `float`.
   endfunction SDL_GetWindowDisplayScale

   function SDL_GetWindowRelativeMouseMode(window) result(on) bind(C, name='SDL_GetWindowRelativeMouseMode')
   !< SDL_GetWindowRelativeMouseMode, SDL_mouse.h.
   import :: c_bool, c_ptr
   implicit none
   type(c_ptr), value :: window !< C `SDL_Window*`.
   logical(c_bool)    :: on     !< C `bool`.
   endfunction SDL_GetWindowRelativeMouseMode

   function SDL_GetKeyboardFocus() result(window) bind(C, name='SDL_GetKeyboardFocus')
   !< SDL_GetKeyboardFocus, SDL_keyboard.h.
   import :: c_ptr
   implicit none
   type(c_ptr) :: window !< C `SDL_Window*`.
   endfunction SDL_GetKeyboardFocus

   function SDL_GetMouseFocus() result(window) bind(C, name='SDL_GetMouseFocus')
   !< SDL_GetMouseFocus, SDL_mouse.h.
   import :: c_ptr
   implicit none
   type(c_ptr) :: window !< C `SDL_Window*`.
   endfunction SDL_GetMouseFocus

   function SDL_GetGlobalMouseState(x, y) result(buttons) bind(C, name='SDL_GetGlobalMouseState')
   !< SDL_GetGlobalMouseState, SDL_mouse.h.
   import :: c_float, c_int32_t
   implicit none
   real(c_float)      :: x       !< C `float*`.
   real(c_float)      :: y       !< C `float*`.
   integer(c_int32_t) :: buttons !< C `SDL_MouseButtonFlags`.
   endfunction SDL_GetGlobalMouseState

   function SDL_GetPerformanceCounter() result(ticks) bind(C, name='SDL_GetPerformanceCounter')
   !< SDL_GetPerformanceCounter, SDL_timer.h.
   import :: c_int64_t
   implicit none
   integer(c_int64_t) :: ticks !< C `Uint64`.
   endfunction SDL_GetPerformanceCounter

   function SDL_GetPerformanceFrequency() result(ticks) bind(C, name='SDL_GetPerformanceFrequency')
   !< SDL_GetPerformanceFrequency, SDL_timer.h.
   import :: c_int64_t
   implicit none
   integer(c_int64_t) :: ticks !< C `Uint64`.
   endfunction SDL_GetPerformanceFrequency

   function SDL_GetCurrentVideoDriver() result(name) bind(C, name='SDL_GetCurrentVideoDriver')
   !< SDL_GetCurrentVideoDriver, SDL_video.h.
   import :: c_ptr
   implicit none
   type(c_ptr) :: name !< C `const char*`.
   endfunction SDL_GetCurrentVideoDriver

   function SDL_CreateSystemCursor(id) result(cursor) bind(C, name='SDL_CreateSystemCursor')
   !< SDL_CreateSystemCursor, SDL_mouse.h.
   import :: c_int, c_ptr
   implicit none
   integer(c_int), value :: id     !< C `SDL_SystemCursor`.
   type(c_ptr)           :: cursor !< C `SDL_Cursor*`.
   endfunction SDL_CreateSystemCursor

   subroutine SDL_DestroyCursor(cursor) bind(C, name='SDL_DestroyCursor')
   !< SDL_DestroyCursor, SDL_mouse.h.
   import :: c_ptr
   implicit none
   type(c_ptr), value :: cursor !< C `SDL_Cursor*`.
   endsubroutine SDL_DestroyCursor

   function SDL_SetCursor(cursor) result(ok) bind(C, name='SDL_SetCursor')
   !< SDL_SetCursor, SDL_mouse.h.
   import :: c_bool, c_ptr
   implicit none
   type(c_ptr), value :: cursor !< C `SDL_Cursor*`.
   logical(c_bool)    :: ok     !< C `bool`.
   endfunction SDL_SetCursor

   function SDL_ShowCursor() result(ok) bind(C, name='SDL_ShowCursor')
   !< SDL_ShowCursor, SDL_mouse.h.
   import :: c_bool
   implicit none
   logical(c_bool) :: ok !< C `bool`.
   endfunction SDL_ShowCursor

   function SDL_HideCursor() result(ok) bind(C, name='SDL_HideCursor')
   !< SDL_HideCursor, SDL_mouse.h.
   import :: c_bool
   implicit none
   logical(c_bool) :: ok !< C `bool`.
   endfunction SDL_HideCursor

   function SDL_HasClipboardText() result(yes) bind(C, name='SDL_HasClipboardText')
   !< SDL_HasClipboardText, SDL_clipboard.h.
   import :: c_bool
   implicit none
   logical(c_bool) :: yes !< C `bool`.
   endfunction SDL_HasClipboardText

   function SDL_GetClipboardText() result(text) bind(C, name='SDL_GetClipboardText')
   !< SDL_GetClipboardText, SDL_clipboard.h (the caller frees the text with SDL_free).
   import :: c_ptr
   implicit none
   type(c_ptr) :: text !< C `char*`.
   endfunction SDL_GetClipboardText

   function SDL_SetClipboardText(text) result(ok) bind(C, name='SDL_SetClipboardText')
   !< SDL_SetClipboardText, SDL_clipboard.h.
   import :: c_bool, c_char
   implicit none
   character(kind=c_char), intent(in) :: text(*) !< C `const char*`.
   logical(c_bool)                    :: ok      !< C `bool`.
   endfunction SDL_SetClipboardText

   subroutine SDL_free(mem) bind(C, name='SDL_free')
   !< SDL_free, SDL_stdinc.h.
   import :: c_ptr
   implicit none
   type(c_ptr), value :: mem !< C `void*`.
   endsubroutine SDL_free

   function SDL_StartTextInput(window) result(ok) bind(C, name='SDL_StartTextInput')
   !< SDL_StartTextInput, SDL_keyboard.h.
   import :: c_bool, c_ptr
   implicit none
   type(c_ptr), value :: window !< C `SDL_Window*`.
   logical(c_bool)    :: ok     !< C `bool`.
   endfunction SDL_StartTextInput

   function SDL_StopTextInput(window) result(ok) bind(C, name='SDL_StopTextInput')
   !< SDL_StopTextInput, SDL_keyboard.h.
   import :: c_bool, c_ptr
   implicit none
   type(c_ptr), value :: window !< C `SDL_Window*`.
   logical(c_bool)    :: ok     !< C `bool`.
   endfunction SDL_StopTextInput

   function SDL_TextInputActive(window) result(on) bind(C, name='SDL_TextInputActive')
   !< SDL_TextInputActive, SDL_keyboard.h.
   import :: c_bool, c_ptr
   implicit none
   type(c_ptr), value :: window !< C `SDL_Window*`.
   logical(c_bool)    :: on     !< C `bool`.
   endfunction SDL_TextInputActive

   function SDL_SetTextInputArea(window, rect, cursor) result(ok) bind(C, name='SDL_SetTextInputArea')
   !< SDL_SetTextInputArea, SDL_keyboard.h.
   import :: c_bool, c_int, c_ptr
   implicit none
   type(c_ptr),    value      :: window  !< C `SDL_Window*`.
   integer(c_int), intent(in) :: rect(4) !< C `const SDL_Rect*` (x, y, w, h).
   integer(c_int), value      :: cursor  !< C `int`.
   logical(c_bool)            :: ok      !< C `bool`.
   endfunction SDL_SetTextInputArea

   function c_strlen(s) result(n) bind(C, name='strlen')
   !< strlen, string.h.
   import :: c_ptr, c_size_t
   implicit none
   type(c_ptr), value :: s !< C `const char*`.
   integer(c_size_t)  :: n !< C `size_t`.
   endfunction c_strlen
endinterface

contains
   ! clipboard and IME (P20)

   subroutine sdl3_get_clipboard_text(text, has_text)
   !< `ImGui_ImplSDL3_GetClipboardText` (the core's `ui_get_clipboard_fn`): SDL's clipboard text, none when the
   !< clipboard holds no text.
   character(len=:), allocatable, intent(out) :: text     !< Text (UTF-8).
   logical,                       intent(out) :: has_text !< A text was read.
   character(kind=c_char), pointer            :: chars(:) !< SDL's text.
   type(c_ptr)                                :: p        !< Its address.
   integer(int32)                             :: n, k     !< Length, counter.

   has_text = .false.
   allocate(character(len=0) :: text)
   if (.not. logical(SDL_HasClipboardText())) return
   p = SDL_GetClipboardText()
   if (.not. c_associated(p)) return
   n = int(c_strlen(p), int32)
   deallocate(text)
   allocate(character(len=n) :: text)
   if (n > 0_int32) then
      call c_f_pointer(p, chars, [n])
      do k = 1_int32, n
         text(k:k) = chars(k)
      enddo
   endif
   call SDL_free(p)
   has_text = .true.
   endsubroutine sdl3_get_clipboard_text

   subroutine sdl3_set_clipboard_text(text)
   !< `ImGui_ImplSDL3_SetClipboardText` (the core's `ui_set_clipboard_fn`): SDL's clipboard set.
   character(len=*), intent(in) :: text !< Text (UTF-8).
   logical(c_bool)              :: ok   !< SDL's result.

   ok = SDL_SetClipboardText(text // c_null_char)
   endsubroutine sdl3_set_clipboard_text

   subroutine sdl3_set_ime_data(bd, want_visible, want_text_input, input_pos, input_line_height)
   !< `ImGui_ImplSDL3_PlatformSetImeData`: the core's IME data kept (the context's `ime_*` when `ime_changed`), applied
   !< by `sdl3_update_ime`.
   type(sdl3_backend), intent(inout) :: bd                !< Backend.
   logical,            intent(in)    :: want_visible      !< WantVisible.
   logical,            intent(in)    :: want_text_input   !< WantTextInput.
   real(c_float),      intent(in)    :: input_pos(2)      !< InputPos [pixels].
   real(c_float),      intent(in)    :: input_line_height !< InputLineHeight [pixels].

   bd%ime_want_visible = want_visible
   bd%ime_want_text_input = want_text_input
   bd%ime_input_pos = input_pos
   bd%ime_input_line_height = input_line_height
   bd%ime_dirty = .true.
   endsubroutine sdl3_set_ime_data

   subroutine sdl3_ime_plan(bd, window, text_input_active, stop, set_area, area, start)
   !< `ImGui_ImplSDL3_UpdateIme`'s decisions for the keyboard's window: stop the text input started on another window
   !< (or when none is wanted), set the input area at the cursor (the IME shown), start the text input; the backend's
   !< `ime_window` and `ime_dirty` updated. `sdl3_update_ime` applies them through SDL.
   type(sdl3_backend), intent(inout) :: bd                !< Backend.
   type(c_ptr),        intent(in)    :: window            !< The window with the keyboard focus (SDL_GetKeyboardFocus).
   logical,            intent(in)    :: text_input_active !< SDL_TextInputActive(window).
   type(c_ptr),        intent(out)   :: stop              !< The window to stop the text input on (null: none).
   logical,            intent(out)   :: set_area          !< Set the input area.
   integer(c_int),     intent(out)   :: area(4)           !< The area (x, y, w, h) [pixels].
   logical,            intent(out)   :: start             !< Start the text input.
   logical                           :: wanted            !< Text input wanted.

   stop = c_null_ptr
   set_area = .false.
   area = 0_c_int
   start = .false.
   wanted = bd%ime_want_visible .or. bd%ime_want_text_input
   if ((.not. wanted .or. .not. same_window(bd%ime_window, window)) .and. c_associated(bd%ime_window)) then
      stop = bd%ime_window
      bd%ime_window = c_null_ptr
   endif
   if (.not. c_associated(window)) return
   if (.not. bd%ime_dirty .and. same_window(bd%ime_window, window)) return
   bd%ime_dirty = .false.
   if (bd%ime_want_visible) then
      area = [int(bd%ime_input_pos(1), c_int), int(bd%ime_input_pos(2), c_int), 1_c_int, &
              int(bd%ime_input_line_height, c_int)]
      set_area = .true.
      bd%ime_window = window
   endif
   start = .not. text_input_active .and. wanted
   endsubroutine sdl3_ime_plan

   subroutine sdl3_update_ime(bd)
   !< `ImGui_ImplSDL3_UpdateIme`: `sdl3_ime_plan` applied through SDL (called with new IME data and at each new frame,
   !< as the backend does).
   type(sdl3_backend), intent(inout) :: bd       !< Backend.
   type(c_ptr)                       :: window   !< Keyboard's window.
   type(c_ptr)                       :: stop     !< Window to stop.
   logical                           :: set_area !< Set the area.
   logical                           :: start    !< Start.
   logical                           :: active   !< Text input active on the window.
   integer(c_int)                    :: area(4)  !< Area.
   logical(c_bool)                   :: ok       !< SDL's result.

   window = SDL_GetKeyboardFocus()
   active = .false.
   if (c_associated(window)) active = logical(SDL_TextInputActive(window))
   call sdl3_ime_plan(bd, window, active, stop, set_area, area, start)
   if (c_associated(stop)) ok = SDL_StopTextInput(stop)
   if (set_area) ok = SDL_SetTextInputArea(window, area, 0_c_int)
   if (start) ok = SDL_StartTextInput(window)
   endsubroutine sdl3_update_ime

   pure function same_window(a, b) result(same)
   !< Two window pointers equal (both null included).
   type(c_ptr), intent(in) :: a    !< Window.
   type(c_ptr), intent(in) :: b    !< Window.
   logical                 :: same !< Equal.

   if (.not. c_associated(a)) then
      same = .not. c_associated(b)
   else
      same = c_associated(a, b)
   endif
   endfunction same_window

   ! setup

   subroutine sdl3_init(bd, window_id, frequency, video_driver)
   !< `ImGui_ImplSDL3_Init`'s state: the window's ID, the counter's frequency, the global mouse state and the mouse
   !< capture of the video driver (windows, cocoa, x11, DIVE, VMAN: capture enabled, after a drag for x11).
   type(sdl3_backend), intent(inout) :: bd           !< Backend.
   integer(int32),     intent(in)    :: window_id    !< The window's ID (SDL_GetWindowID).
   integer(int64),     intent(in)    :: frequency    !< SDL_GetPerformanceFrequency.
   character(len=*),   intent(in)    :: video_driver !< SDL_GetCurrentVideoDriver.
   character(len=*), parameter       :: WHITELIST(5) = ['windows', 'cocoa  ', 'x11    ', 'DIVE   ', 'VMAN   '] !< Drivers
                                                                                  !< with a global mouse state.
   integer(int32)                    :: k            !< Driver.
   integer(int32)                    :: n            !< Its name's length.

   bd%window_id = window_id
   bd%frequency = frequency
   bd%time = 0_int64
   bd%mouse_window_id = 0_int32
   bd%mouse_buttons_down = 0_int32
   bd%mouse_pending_leave_frame = 0_int32
   bd%mouse_can_use_global_state = .false.
   bd%mouse_capture_mode = SDL3_CAPTURE_DISABLED
   bd%want_update_monitors = .false.
   bd%want_update_gamepads_list = .true.
   bd%request_close = .false.
   bd%request_move = .false.
   bd%request_resize = .false.
   bd%last_cursor = -1_int32
   do k = 1_int32, size(WHITELIST, kind=int32)
      n = len_trim(WHITELIST(k), kind=int32)
      if (len(video_driver, kind=int32) < n) cycle
      if (video_driver(1:n) /= WHITELIST(k)(1:n)) cycle
      bd%mouse_can_use_global_state = .true.
      if (k == 3_int32) then
         bd%mouse_capture_mode = SDL3_CAPTURE_ENABLED_AFTER_DRAG
      else
         bd%mouse_capture_mode = SDL3_CAPTURE_ENABLED
      endif
   enddo
   endsubroutine sdl3_init

   subroutine sdl3_init_for_window(bd, window)
   !< `ImGui_ImplSDL3_Init` for an SDL window: `sdl3_init` with the window's ID, the counter's frequency and the video
   !< driver read from SDL, and the system cursors created (a driver without them leaves them null).
   type(sdl3_backend), intent(inout) :: bd      !< Backend.
   type(c_ptr),        intent(in)    :: window  !< SDL window (`SDL_Window*`).
   character(kind=c_char), pointer   :: name(:) !< The driver's name.
   character(len=32)                 :: driver  !< The same, as a string.
   type(c_ptr)                       :: p       !< Its address.
   integer(int32)                    :: k, n    !< Character, cursor; length.

   driver = ''
   p = SDL_GetCurrentVideoDriver()
   if (c_associated(p)) then
      n = int(min(c_strlen(p), int(len(driver), c_size_t)), int32)
      call c_f_pointer(p, name, [n])
      do k = 1_int32, n
         driver(k:k) = name(k)
      enddo
   else
      n = 0_int32
   endif
   bd%window = window
   call sdl3_init(bd, int(SDL_GetWindowID(window), int32), int(SDL_GetPerformanceFrequency(), int64), driver(1:n))
   do k = 0_int32, int(ImGuiMouseCursor_COUNT, int32) - 1_int32
      bd%cursors(k) = SDL_CreateSystemCursor(int(SYSTEM_CURSOR(k), c_int))
      bd%cursor_created(k) = c_associated(bd%cursors(k))
   enddo
   endsubroutine sdl3_init_for_window

   subroutine sdl3_shutdown(bd)
   !< `ImGui_ImplSDL3_Shutdown`: the system cursors destroyed.
   type(sdl3_backend), intent(inout) :: bd !< Backend.
   integer(int32)                    :: k  !< Cursor.

   do k = 0_int32, int(ImGuiMouseCursor_COUNT, int32) - 1_int32
      if (c_associated(bd%cursors(k))) call SDL_DestroyCursor(bd%cursors(k))
      bd%cursors(k) = c_null_ptr
      bd%cursor_created(k) = .false.
   enddo
   bd%last_cursor = -1_int32
   endsubroutine sdl3_shutdown

   ! events

   function sdl3_process_event(bd, io, event, frame_count) result(used)
   !< `ImGui_ImplSDL3_ProcessEvent`: an SDL event queued to the IO as the backend queues it to Dear ImGui's.
   type(sdl3_backend), intent(inout) :: bd          !< Backend.
   type(io_state),     intent(inout) :: io          !< IO.
   type(sdl3_event),   intent(in)    :: event       !< SDL event.
   integer(int32),     intent(in)    :: frame_count !< The core's frame count (`GetFrameCount`).
   logical                           :: used        !< The event is the backend's (its return value).
   type(sdl3_mouse_motion_event)     :: motion      !< As a move.
   type(sdl3_mouse_wheel_event)      :: wheel       !< As a wheel.
   type(sdl3_mouse_button_event)     :: button      !< As a button.
   type(sdl3_text_input_event)       :: text        !< As text.
   type(sdl3_keyboard_event)         :: key         !< As a key.
   type(sdl3_window_event)           :: window      !< As a window's event.
   integer(int32)                    :: b           !< Dear ImGui's button.

   used = .false.
   select case (event%type)
   case (SDL3_EVENT_MOUSE_MOTION)
      motion = transfer(event, motion)
      if (motion%window_id /= bd%window_id) return
      call io_add_mouse_source(io, mouse_source(motion%which))
      call io_add_mouse_pos(io, motion%x, motion%y)
      used = .true.
   case (SDL3_EVENT_MOUSE_WHEEL)
      wheel = transfer(event, wheel)
      if (wheel%window_id /= bd%window_id) return
      call io_add_mouse_source(io, mouse_source(wheel%which))
      call io_add_mouse_wheel(io, -wheel%x, wheel%y)
      used = .true.
   case (SDL3_EVENT_MOUSE_BUTTON_DOWN, SDL3_EVENT_MOUSE_BUTTON_UP)
      button = transfer(event, button)
      if (button%window_id /= bd%window_id) return
      select case (iand(int(button%button, int32), 255_int32))
      case (1_int32)
         b = 0_int32
      case (3_int32)
         b = 1_int32
      case (2_int32)
         b = 2_int32
      case (4_int32)
         b = 3_int32
      case (5_int32)
         b = 4_int32
      case default
         return
      endselect
      call io_add_mouse_source(io, mouse_source(button%which))
      call io_add_mouse_button(io, b, event%type == SDL3_EVENT_MOUSE_BUTTON_DOWN)
      if (event%type == SDL3_EVENT_MOUSE_BUTTON_DOWN) then
         bd%mouse_buttons_down = ibset(bd%mouse_buttons_down, b)
      else
         bd%mouse_buttons_down = ibclr(bd%mouse_buttons_down, b)
      endif
      used = .true.
   case (SDL3_EVENT_TEXT_INPUT)
      text = transfer(event, text)
      if (text%window_id /= bd%window_id) return
      call add_text(bd, io, text%text)
      used = .true.
   case (SDL3_EVENT_KEY_DOWN, SDL3_EVENT_KEY_UP)
      key = transfer(event, key)
      if (key%window_id /= bd%window_id) return
      call update_key_modifiers(io, iand(int(key%mod, int32), 65535_int32))
      call io_add_key(io, sdl3_key_to_imgui(key%key, key%scancode), event%type == SDL3_EVENT_KEY_DOWN)
      used = .true.
   case (SDL3_EVENT_DISPLAY_ORIENTATION, SDL3_EVENT_DISPLAY_ADDED, SDL3_EVENT_DISPLAY_REMOVED, &
         SDL3_EVENT_DISPLAY_MOVED, SDL3_EVENT_DISPLAY_CONTENT_SCALE_CHANGED, SDL3_EVENT_DISPLAY_USABLE_BOUNDS_CHANGED)
      bd%want_update_monitors = .true.
      used = .true.
   case (SDL3_EVENT_WINDOW_MOUSE_ENTER)
      window = transfer(event, window)
      if (window%window_id /= bd%window_id) return
      bd%mouse_window_id = window%window_id
      bd%mouse_pending_leave_frame = 0_int32
      used = .true.
   case (SDL3_EVENT_WINDOW_MOUSE_LEAVE)
      window = transfer(event, window)
      if (window%window_id /= bd%window_id) return
      bd%mouse_pending_leave_frame = frame_count + 1_int32
      used = .true.
   case (SDL3_EVENT_WINDOW_FOCUS_GAINED, SDL3_EVENT_WINDOW_FOCUS_LOST)
      window = transfer(event, window)
      if (window%window_id /= bd%window_id) return
      call io_add_focus(io, event%type == SDL3_EVENT_WINDOW_FOCUS_GAINED)
      used = .true.
   case (SDL3_EVENT_WINDOW_CLOSE_REQUESTED, SDL3_EVENT_WINDOW_MOVED, SDL3_EVENT_WINDOW_RESIZED)
      window = transfer(event, window)
      if (window%window_id /= bd%window_id) return
      if (event%type == SDL3_EVENT_WINDOW_CLOSE_REQUESTED) bd%request_close = .true.
      if (event%type == SDL3_EVENT_WINDOW_MOVED) bd%request_move = .true.
      if (event%type == SDL3_EVENT_WINDOW_RESIZED) bd%request_resize = .true.
      used = .true.
   case (SDL3_EVENT_GAMEPAD_ADDED, SDL3_EVENT_GAMEPAD_REMOVED)
      bd%want_update_gamepads_list = .true.
      used = .true.
   case default
   endselect
   endfunction sdl3_process_event

   pure function sdl3_key_to_imgui(keycode, scancode) result(key)
   !< `ImGui_ImplSDL3_KeyEventToImGuiKey`: the `ImGuiKey` of an SDL key, by its scancode for the keypad, else by its
   !< keycode, else by its scancode for the punctuation keys whose keycode the layout changes; `ImGuiKey_None` else.
   integer(int32), intent(in) :: keycode  !< SDL_Keycode (Uint32).
   integer(int32), intent(in) :: scancode !< SDL_Scancode.
   integer(int32)             :: key      !< ImGuiKey.
   integer(int32), parameter  :: X = SDL3_KEYCODE_EXTENDED !< SDLK_SCANCODE_MASK.

   ! the keypad by scancode (SDL3's keycodes do not tell its keys from the main ones)
   select case (scancode)
   case (89_int32:97_int32) ! SDL_SCANCODE_KP_1 to KP_9
      key = ImGuiKey_Keypad1 + (scancode - 89_int32)
   case (98_int32) ! SDL_SCANCODE_KP_0
      key = ImGuiKey_Keypad0
   case (99_int32) ! SDL_SCANCODE_KP_PERIOD
      key = ImGuiKey_KeypadDecimal
   case (84_int32) ! SDL_SCANCODE_KP_DIVIDE
      key = ImGuiKey_KeypadDivide
   case (85_int32) ! SDL_SCANCODE_KP_MULTIPLY
      key = ImGuiKey_KeypadMultiply
   case (86_int32) ! SDL_SCANCODE_KP_MINUS
      key = ImGuiKey_KeypadSubtract
   case (87_int32) ! SDL_SCANCODE_KP_PLUS
      key = ImGuiKey_KeypadAdd
   case (88_int32) ! SDL_SCANCODE_KP_ENTER
      key = ImGuiKey_KeypadEnter
   case (103_int32) ! SDL_SCANCODE_KP_EQUALS
      key = ImGuiKey_KeypadEqual
   case default
      key = ImGuiKey_None
   endselect
   if (key /= ImGuiKey_None) return
   ! by keycode
   select case (keycode)
   case (9_int32) ! SDLK_TAB
      key = ImGuiKey_Tab
   case (X + 80_int32) ! SDLK_LEFT
      key = ImGuiKey_LeftArrow
   case (X + 79_int32) ! SDLK_RIGHT
      key = ImGuiKey_RightArrow
   case (X + 82_int32) ! SDLK_UP
      key = ImGuiKey_UpArrow
   case (X + 81_int32) ! SDLK_DOWN
      key = ImGuiKey_DownArrow
   case (X + 75_int32) ! SDLK_PAGEUP
      key = ImGuiKey_PageUp
   case (X + 78_int32) ! SDLK_PAGEDOWN
      key = ImGuiKey_PageDown
   case (X + 74_int32) ! SDLK_HOME
      key = ImGuiKey_Home
   case (X + 77_int32) ! SDLK_END
      key = ImGuiKey_End
   case (X + 73_int32) ! SDLK_INSERT
      key = ImGuiKey_Insert
   case (127_int32) ! SDLK_DELETE
      key = ImGuiKey_Delete
   case (8_int32) ! SDLK_BACKSPACE
      key = ImGuiKey_Backspace
   case (32_int32) ! SDLK_SPACE
      key = ImGuiKey_Space
   case (13_int32) ! SDLK_RETURN
      key = ImGuiKey_Enter
   case (27_int32) ! SDLK_ESCAPE
      key = ImGuiKey_Escape
   case (44_int32) ! SDLK_COMMA
      key = ImGuiKey_Comma
   case (46_int32) ! SDLK_PERIOD
      key = ImGuiKey_Period
   case (59_int32) ! SDLK_SEMICOLON
      key = ImGuiKey_Semicolon
   case (X + 57_int32) ! SDLK_CAPSLOCK
      key = ImGuiKey_CapsLock
   case (X + 71_int32) ! SDLK_SCROLLLOCK
      key = ImGuiKey_ScrollLock
   case (X + 83_int32) ! SDLK_NUMLOCKCLEAR
      key = ImGuiKey_NumLock
   case (X + 70_int32) ! SDLK_PRINTSCREEN
      key = ImGuiKey_PrintScreen
   case (X + 72_int32) ! SDLK_PAUSE
      key = ImGuiKey_Pause
   case (X + 224_int32) ! SDLK_LCTRL
      key = ImGuiKey_LeftCtrl
   case (X + 225_int32) ! SDLK_LSHIFT
      key = ImGuiKey_LeftShift
   case (X + 226_int32) ! SDLK_LALT
      key = ImGuiKey_LeftAlt
   case (X + 227_int32) ! SDLK_LGUI
      key = ImGuiKey_LeftSuper
   case (X + 228_int32) ! SDLK_RCTRL
      key = ImGuiKey_RightCtrl
   case (X + 229_int32) ! SDLK_RSHIFT
      key = ImGuiKey_RightShift
   case (X + 230_int32) ! SDLK_RALT
      key = ImGuiKey_RightAlt
   case (X + 231_int32) ! SDLK_RGUI
      key = ImGuiKey_RightSuper
   case (X + 101_int32) ! SDLK_APPLICATION
      key = ImGuiKey_Menu
   case (48_int32:57_int32) ! SDLK_0 to SDLK_9
      key = ImGuiKey_0 + (keycode - 48_int32)
   case (97_int32:122_int32) ! SDLK_A to SDLK_Z
      key = ImGuiKey_A + (keycode - 97_int32)
   case (X + 58_int32:X + 69_int32) ! SDLK_F1 to SDLK_F12
      key = ImGuiKey_F1 + (keycode - X - 58_int32)
   case (X + 104_int32:X + 115_int32) ! SDLK_F13 to SDLK_F24
      key = ImGuiKey_F13 + (keycode - X - 104_int32)
   case (X + 282_int32) ! SDLK_AC_BACK
      key = ImGuiKey_AppBack
   case (X + 283_int32) ! SDLK_AC_FORWARD
      key = ImGuiKey_AppForward
   case default
      key = ImGuiKey_None
   endselect
   if (key /= ImGuiKey_None) return
   ! by scancode, the punctuation
   select case (scancode)
   case (53_int32) ! SDL_SCANCODE_GRAVE
      key = ImGuiKey_GraveAccent
   case (45_int32) ! SDL_SCANCODE_MINUS
      key = ImGuiKey_Minus
   case (46_int32) ! SDL_SCANCODE_EQUALS
      key = ImGuiKey_Equal
   case (47_int32) ! SDL_SCANCODE_LEFTBRACKET
      key = ImGuiKey_LeftBracket
   case (48_int32) ! SDL_SCANCODE_RIGHTBRACKET
      key = ImGuiKey_RightBracket
   case (100_int32) ! SDL_SCANCODE_NONUSBACKSLASH
      key = ImGuiKey_Oem102
   case (49_int32) ! SDL_SCANCODE_BACKSLASH
      key = ImGuiKey_Backslash
   case (51_int32) ! SDL_SCANCODE_SEMICOLON
      key = ImGuiKey_Semicolon
   case (52_int32) ! SDL_SCANCODE_APOSTROPHE
      key = ImGuiKey_Apostrophe
   case (54_int32) ! SDL_SCANCODE_COMMA
      key = ImGuiKey_Comma
   case (55_int32) ! SDL_SCANCODE_PERIOD
      key = ImGuiKey_Period
   case (56_int32) ! SDL_SCANCODE_SLASH
      key = ImGuiKey_Slash
   case default
   endselect
   endfunction sdl3_key_to_imgui

   ! frames

   subroutine sdl3_new_frame(bd, io, frame, frame_count, display_size, fb_scale, dt)
   !< `ImGui_ImplSDL3_NewFrame`'s part that reaches the IO: the display size and scale, the frame's time, the mouse
   !< leaving the window, the global mouse position, the capture wanted; called before the core's new frame.
   type(sdl3_backend),     intent(inout) :: bd              !< Backend.
   type(io_state),         intent(inout) :: io              !< IO.
   type(sdl3_frame_input), intent(in)    :: frame           !< The window's state.
   integer(int32),         intent(in)    :: frame_count     !< The core's frame count (`GetFrameCount`).
   real(c_float),          intent(out)   :: display_size(2) !< DisplaySize [points].
   real(c_float),          intent(out)   :: fb_scale(2)     !< DisplayFramebufferScale.
   real(c_float),          intent(out)   :: dt              !< DeltaTime [s].
   integer(int32)                        :: w, h            !< The window's size, 0 when minimized.
   integer(int64)                        :: now             !< The counter.
   integer(int32)                        :: b               !< Button.
   logical                               :: drag            !< A button is dragging.

   ! the display
   w = frame%window_size(1)
   h = frame%window_size(2)
   if (frame%minimized) then
      w = 0_int32
      h = 0_int32
   endif
#if defined(__APPLE__)
   fb_scale = frame%display_scale
#else
   fb_scale = 1.0_c_float
   if (w > 0_int32) fb_scale(1) = real(frame%pixel_size(1), c_float) / real(w, c_float)
   if (h > 0_int32) fb_scale(2) = real(frame%pixel_size(2), c_float) / real(h, c_float)
#endif
   display_size(1) = real(w, c_float)
   display_size(2) = real(h, c_float)
   bd%want_update_monitors = .false. ! the monitors (multi-viewports) are not the core's
   ! the time
   now = frame%counter
   if (now <= bd%time) now = bd%time + 1_int64
   if (bd%time /= 0_int64) then
      dt = real(real(now - bd%time, real64) / real(bd%frequency, real64), c_float)
   else
      dt = 1.0_c_float / 60.0_c_float
   endif
   bd%time = now
   ! the mouse left the window (delayed a frame) and no button is down
   if (bd%mouse_pending_leave_frame /= 0_int32 .and. bd%mouse_pending_leave_frame >= frame_count .and. &
       bd%mouse_buttons_down == 0_int32) then
      bd%mouse_window_id = 0_int32
      bd%mouse_pending_leave_frame = 0_int32
      call io_add_mouse_pos(io, -FLT_MAX, -FLT_MAX)
   endif
   ! the capture (UpdateMouseData)
   select case (bd%mouse_capture_mode)
   case (SDL3_CAPTURE_ENABLED)
      bd%capture_mouse = merge(1_int32, 0_int32, bd%mouse_buttons_down /= 0_int32)
   case (SDL3_CAPTURE_ENABLED_AFTER_DRAG)
      drag = .false.
      do b = 0_int32, IO_MOUSE_BUTTONS - 1_int32
         if (io%mouse_down(b)) then
            if (io%mouse_drag_max_distance_sqr(b) >= 1.0_c_float) drag = .true.
         endif
      enddo
      bd%capture_mouse = merge(1_int32, 0_int32, drag)
   case default
      bd%capture_mouse = -1_int32
   endselect
   ! focused but not hovered: the global mouse position, in the window
   if (frame%app_focused) then
      if (.not. frame%mouse_hovered .and. bd%mouse_can_use_global_state .and. bd%mouse_buttons_down == 0_int32 .and. &
          .not. frame%relative_mouse_mode) then
         call io_add_mouse_pos(io, frame%global_mouse(1) - real(frame%window_pos(1), c_float), &
                               frame%global_mouse(2) - real(frame%window_pos(2), c_float))
      endif
   endif
   bd%want_update_gamepads_list = .false. ! the gamepads are not the core's
   endsubroutine sdl3_new_frame

   subroutine sdl3_end_frame(bd)
   !< The backend's part of `EndFrame`: the window's requests cleared (`UpdateViewportsEndFrame`'s
   !< `ClearRequestFlags` of the main viewport); called with the core's end of frame.
   type(sdl3_backend), intent(inout) :: bd !< Backend.

   bd%request_close = .false.
   bd%request_move = .false.
   bd%request_resize = .false.
   endsubroutine sdl3_end_frame

   subroutine sdl3_query_frame(bd, frame)
   !< The window's state at a new frame read from SDL (`bd%window`), as `ImGui_ImplSDL3_NewFrame` reads it: the global
   !< mouse state and the window's position only when the backend would read them.
   type(sdl3_backend),     intent(in)  :: bd    !< Backend.
   type(sdl3_frame_input), intent(out) :: frame !< The window's state.
   integer(c_int)                      :: a, b  !< Width and height, or position.
   real(c_float)                       :: x, y  !< Global mouse position.
   type(c_ptr)                         :: focus !< The window with the keyboard focus.

   if (SDL_GetWindowSize(bd%window, a, b)) continue
   frame%window_size = [int(a, int32), int(b, int32)]
   frame%minimized = iand(int(SDL_GetWindowFlags(bd%window), int64), WINDOW_MINIMIZED) /= 0_int64
#if defined(__APPLE__)
   frame%display_scale = SDL_GetWindowDisplayScale(bd%window)
#else
   if (SDL_GetWindowSizeInPixels(bd%window, a, b)) continue
   frame%pixel_size = [int(a, int32), int(b, int32)]
#endif
   frame%counter = int(SDL_GetPerformanceCounter(), int64)
   focus = SDL_GetKeyboardFocus()
   frame%app_focused = .false.
   if (c_associated(focus)) frame%app_focused = c_associated(focus, bd%window)
   frame%mouse_hovered = c_associated(SDL_GetMouseFocus())
   frame%relative_mouse_mode = logical(SDL_GetWindowRelativeMouseMode(bd%window))
   if (frame%app_focused .and. .not. frame%mouse_hovered .and. bd%mouse_can_use_global_state .and. &
       bd%mouse_buttons_down == 0_int32 .and. .not. frame%relative_mouse_mode) then
      if (SDL_GetGlobalMouseState(x, y) /= 0_c_int32_t) continue
      if (SDL_GetWindowPosition(bd%window, a, b)) continue
      frame%global_mouse = [x, y]
      frame%window_pos = [int(a, int32), int(b, int32)]
   endif
   endsubroutine sdl3_query_frame

   subroutine sdl3_mouse_cursor(bd, cursor, draw_cursor, no_cursor_change, hide, set_cursor)
   !< `ImGui_ImplSDL3_UpdateMouseCursor`'s decision: hide the OS cursor when the core draws it or wants none, else
   !< show it, setting its shape (the cursor's SDL cursor, else the arrow's) when it is not the last one set.
   type(sdl3_backend), intent(inout) :: bd               !< Backend.
   integer(int32),     intent(in)    :: cursor           !< The core's cursor (`GetMouseCursor`, ImGuiMouseCursor).
   logical,            intent(in)    :: draw_cursor      !< The core draws the cursor (`MouseDrawCursor`).
   logical,            intent(in)    :: no_cursor_change !< `ImGuiConfigFlags_NoMouseCursorChange`: nothing done.
   integer(int32),     intent(out)   :: hide             !< 1 hide the OS cursor, 0 show it, -1 neither.
   integer(int32),     intent(out)   :: set_cursor       !< Cursor to set (SDL_SetCursor), -1 none (also for a null
                                                         !< SDL cursor: the shape is set only when it changes).
   integer(int32)                    :: expected         !< The SDL cursor wanted (-1: null).

   hide = -1_int32
   set_cursor = -1_int32
   if (no_cursor_change) return
   if (draw_cursor .or. cursor == ImGuiMouseCursor_None) then
      hide = 1_int32
      return
   endif
   expected = -1_int32
   if (cursor >= 0_int32 .and. cursor < ImGuiMouseCursor_COUNT) then
      if (bd%cursor_created(cursor)) expected = cursor
   endif
   if (expected < 0_int32) then
      if (bd%cursor_created(ImGuiMouseCursor_Arrow)) expected = ImGuiMouseCursor_Arrow
   endif
   if (bd%last_cursor /= expected) then
      set_cursor = expected
      bd%last_cursor = expected
   endif
   hide = 0_int32
   endsubroutine sdl3_mouse_cursor

   subroutine sdl3_update_mouse_cursor(bd, cursor, draw_cursor, no_cursor_change)
   !< `ImGui_ImplSDL3_UpdateMouseCursor`: `sdl3_mouse_cursor`'s decision applied through SDL.
   type(sdl3_backend), intent(inout) :: bd               !< Backend.
   integer(int32),     intent(in)    :: cursor           !< The core's cursor (ImGuiMouseCursor).
   logical,            intent(in)    :: draw_cursor      !< The core draws the cursor.
   logical,            intent(in)    :: no_cursor_change !< Nothing done.
   integer(int32)                    :: hide             !< Hide, show or neither.
   integer(int32)                    :: set_cursor       !< Cursor to set.
   type(c_ptr)                       :: p                !< Its SDL cursor (null when not created).

   call sdl3_mouse_cursor(bd, cursor, draw_cursor, no_cursor_change, hide, set_cursor)
   if (hide == 1_int32) then
      if (SDL_HideCursor()) continue
   elseif (hide == 0_int32) then
      if (set_cursor >= 0_int32) then
         p = bd%cursors(set_cursor)
         if (SDL_SetCursor(p)) continue
      endif
      if (SDL_ShowCursor()) continue
   endif
   endsubroutine sdl3_update_mouse_cursor

   ! private

   pure function mouse_source(which) result(source)
   !< The mouse source of an SDL mouse: a touch for SDL_TOUCH_MOUSEID, else a mouse.
   integer(int32), intent(in) :: which  !< SDL_MouseID.
   integer(int32)             :: source !< `IO_MOUSE_SOURCE_*`.

   source = IO_MOUSE_SOURCE_MOUSE
   if (which == SDL3_TOUCH_MOUSEID) source = IO_MOUSE_SOURCE_TOUCH
   endfunction mouse_source

   subroutine update_key_modifiers(io, mods)
   !< `ImGui_ImplSDL3_UpdateKeyModifiers`: the four modifiers' states from SDL's.
   type(io_state), intent(inout) :: io   !< IO.
   integer(int32), intent(in)    :: mods !< SDL_Keymod.

   call io_add_key(io, int(ImGuiMod_Ctrl, int32), iand(mods, KMOD_CTRL) /= 0_int32)
   call io_add_key(io, int(ImGuiMod_Shift, int32), iand(mods, KMOD_SHIFT) /= 0_int32)
   call io_add_key(io, int(ImGuiMod_Alt, int32), iand(mods, KMOD_ALT) /= 0_int32)
   call io_add_key(io, int(ImGuiMod_Super, int32), iand(mods, KMOD_GUI) /= 0_int32)
   endsubroutine update_key_modifiers

   subroutine add_text(bd, io, p)
   !< A text event's UTF-8 text queued (`AddInputCharactersUTF8`), copied into the backend's buffer first.
   type(sdl3_backend), intent(inout) :: bd       !< Backend.
   type(io_state),     intent(inout) :: io       !< IO.
   type(c_ptr),        intent(in)    :: p        !< NUL-terminated text.
   character(kind=c_char), pointer   :: s(:)     !< The text's bytes.
   integer(int32)                    :: n, k, cap !< Length, byte, buffer's size.

   if (.not. c_associated(p)) return
   n = int(c_strlen(p), int32)
   if (n == 0_int32) return
   call c_f_pointer(p, s, [n])
   if (.not. allocated(bd%text)) then
      cap = max(64_int32, n)
      allocate(character(len=cap) :: bd%text)
   elseif (len(bd%text, kind=int32) < n) then
      cap = max(2_int32 * len(bd%text, kind=int32), n)
      deallocate(bd%text)
      allocate(character(len=cap) :: bd%text)
   endif
   do k = 1_int32, n
      bd%text(k:k) = s(k)
   enddo
   call io_add_chars_utf8(io, bd%text(1:n))
   endsubroutine add_text
endmodule figure_ui_sdl3
