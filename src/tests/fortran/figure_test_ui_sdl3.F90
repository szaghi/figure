!< figure_test_ui_sdl3, the Fortran core's SDL3 backend (figure_ui_sdl3) against Dear ImGui's, frame by frame.
program figure_test_ui_sdl3
!< figure_test_ui_sdl3, the Fortran core's SDL3 backend (figure_ui_sdl3) against Dear ImGui's, frame by frame.
!<
!< szaghi/figure#15 P17, Implementation B. A headless application runs NF frames with Dear ImGui's SDL3 backend
!< (imgui_impl_sdl3.cpp, in libfigure_native.a, called by its C++ names: Itanium ABI) initialised on an offscreen SDL
!< window (`SDL_VIDEO_DRIVER` offscreen, hidden at first). Before each frame the same `SDL_Event`s, built here through
!< figure_ui_sdl3's bind(C) types, are given to `ImGui_ImplSDL3_ProcessEvent` and to `sdl3_process_event`, whose
!< return values must agree, as must, right after each event, the backend's mouse window, buttons down, pending leave,
!< monitors' and gamepads' flags and the main viewport's `PlatformRequestMove`, `Resize` and `Close` (and these three
!< after Dear ImGui's `EndFrame` and `sdl3_end_frame`); then `ImGui_ImplSDL3_NewFrame` runs and `sdl3_new_frame` with
!< the window's state read by `sdl3_query_frame` (the performance counter taken as the backend read it: its `Time` after
!< the call, or B's own
!< reading when the backend's clock was pushed ahead, so that both take the counter-did-not-advance branch), and the
!< display size, the framebuffer scale, the time step, the backend's state (window ID, time, the window under the
!< mouse, the buttons down, the pending leave, the monitors' and gamepads' flags, the capture mode, the global mouse
!< state, the cursors) and the OS cursor's visibility are compared; after Dear ImGui's `NewFrame`, `io_new_frame` runs
!< and the two IO states are compared value by value as figure_test_ui_io compares them, every value equal bit for bit.
!<
!< The events: moves (floored, repeated, another window's), the five buttons and unknown ones, wheels (fractions,
!< both axes, the horizontal sign flipped, a zero turn, a touch's), a touch's move and press, the mouse leaving the
!< window (applied at the next frame; not while a button is down) and entering it; every key of the backend's
!< mapping table (the keypad by scancode, the keycodes, the punctuation by scancode), two at a time with nine
!< modifier combinations, key repeats, an unmapped key; UTF-8 text (two-, three- and four-byte characters, invalid
!< sequences), with and without a text field active (keys and characters interleaved); the focus lost and gained;
!< the display, gamepad and window events; events of other types and of other windows; and the window's own events,
!< polled from SDL after a resize and a show (SDL's layout, not this test's). The cursor: hidden for
!< `ImGuiMouseCursor_None` and for `MouseDrawCursor`, untouched with `ImGuiConfigFlags_NoMouseCursorChange`.
!<
!< Checked too: the bind(C) types' sizes and offsets equal SDL 3.4's (`sizeof`, `offsetof` of SDL_Event's members by a
!< C program compiled against include/SDL3, x86-64 and aarch64), and `sdl3_key_to_imgui` equals
!< `ImGui_ImplSDL3_KeyEventToImGuiKey` on every scancode (0 to 511) with every keycode of 0 to 511 and of the extended
!< range (SDLK_SCANCODE_MASK + 0 to 511). Not reachable here (offscreen has no global mouse state, no minimized flag
!< and no system cursors): the global mouse position, the capture, the minimized size, the cursor shapes; they are
!< checked on B alone against the backend's code paths.
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_double, c_f_pointer, c_float, c_funptr, c_int, &
                                        c_int16_t, c_int32_t, c_int64_t, c_int8_t, c_intptr_t, c_loc, c_null_char,    &
                                        c_null_funptr, c_null_ptr, c_ptr, c_size_t, c_sizeof
use, intrinsic :: iso_fortran_env, only : int32, int64, output_unit, real64
use figure, only : app_object
use figure_cimgui, only : im_vec2, igBegin, igEnd, igGetFrameCount, igGetIO_Nil, igGetMainViewport, igGetMouseCursor, &
                          igGetTime, &
                          igSetKeyboardFocusHere, igSetMouseCursor, igSetNextWindowPos
use figure_cimgui_enums, only : ImGuiKey_None, ImGuiMouseCursor_None, ImGuiMouseCursor_Arrow, ImGuiMouseCursor_Hand, &
                                ImGuiMouseCursor_COUNT, ImGuiConfigFlags_NoMouseCursorChange
use figure_ui_io, only : io_state, io_end_frame, io_new_frame, io_mouse_pos_valid, IO_KEYS, IO_MOUSE_BUTTONS
use figure_ui_sdl3, only : sdl3_backend, sdl3_event, sdl3_frame_input, sdl3_keyboard_event, sdl3_mouse_button_event,     &
                           sdl3_mouse_motion_event, sdl3_mouse_wheel_event, sdl3_text_input_event, sdl3_window_event,    &
                           sdl3_end_frame, sdl3_init, sdl3_init_for_window, sdl3_key_to_imgui, sdl3_mouse_cursor,       &
                           sdl3_new_frame, sdl3_process_event, sdl3_query_frame, sdl3_shutdown, SDL3_CAPTURE_DISABLED,  &
                           SDL3_CAPTURE_ENABLED, SDL3_CAPTURE_ENABLED_AFTER_DRAG, SDL3_EVENT_DISPLAY_ADDED,             &
                           SDL3_EVENT_DISPLAY_CONTENT_SCALE_CHANGED, SDL3_EVENT_DISPLAY_MOVED,                          &
                           SDL3_EVENT_DISPLAY_ORIENTATION, SDL3_EVENT_DISPLAY_REMOVED,                                  &
                           SDL3_EVENT_DISPLAY_USABLE_BOUNDS_CHANGED, SDL3_EVENT_GAMEPAD_ADDED,                          &
                           SDL3_EVENT_GAMEPAD_REMOVED, SDL3_EVENT_KEY_DOWN, SDL3_EVENT_KEY_UP,                          &
                           SDL3_EVENT_MOUSE_BUTTON_DOWN, SDL3_EVENT_MOUSE_BUTTON_UP, SDL3_EVENT_MOUSE_MOTION,           &
                           SDL3_EVENT_MOUSE_WHEEL, SDL3_EVENT_QUIT, SDL3_EVENT_TEXT_EDITING, SDL3_EVENT_TEXT_INPUT,     &
                           SDL3_EVENT_WINDOW_CLOSE_REQUESTED, SDL3_EVENT_WINDOW_FOCUS_GAINED,                           &
                           SDL3_EVENT_WINDOW_FOCUS_LOST, SDL3_EVENT_WINDOW_MOUSE_ENTER, SDL3_EVENT_WINDOW_MOUSE_LEAVE,  &
                           SDL3_EVENT_WINDOW_MOVED, SDL3_EVENT_WINDOW_RESIZED, SDL3_KEYCODE_EXTENDED, SDL3_KMOD_LALT,    &
                           SDL3_KMOD_LCTRL, SDL3_KMOD_LGUI, SDL3_KMOD_LSHIFT, SDL3_KMOD_RALT, SDL3_KMOD_RCTRL,          &
                           SDL3_KMOD_RGUI, SDL3_KMOD_RSHIFT, SDL3_TOUCH_MOUSEID

implicit none

interface
   function ImGui_ImplSDL3_InitForOther(window) result(ok) bind(C, name='_Z27ImGui_ImplSDL3_InitForOtherP10SDL_Window')
   !< ImGui_ImplSDL3_InitForOther, imgui_impl_sdl3.h (C++ linkage).
   import :: c_bool, c_ptr
   implicit none
   type(c_ptr), value :: window !< C `SDL_Window*`.
   logical(c_bool)    :: ok     !< C `bool`.
   endfunction ImGui_ImplSDL3_InitForOther

   subroutine ImGui_ImplSDL3_Shutdown() bind(C, name='_Z23ImGui_ImplSDL3_Shutdownv')
   !< ImGui_ImplSDL3_Shutdown, imgui_impl_sdl3.h (C++ linkage).
   endsubroutine ImGui_ImplSDL3_Shutdown

   subroutine ImGui_ImplSDL3_NewFrame() bind(C, name='_Z23ImGui_ImplSDL3_NewFramev')
   !< ImGui_ImplSDL3_NewFrame, imgui_impl_sdl3.h (C++ linkage).
   endsubroutine ImGui_ImplSDL3_NewFrame

   function ImGui_ImplSDL3_ProcessEvent(event) result(used) bind(C, name='_Z27ImGui_ImplSDL3_ProcessEventPK9SDL_Event')
   !< ImGui_ImplSDL3_ProcessEvent, imgui_impl_sdl3.h (C++ linkage).
   import :: c_bool, sdl3_event
   implicit none
   type(sdl3_event), intent(in) :: event !< C `const SDL_Event*`.
   logical(c_bool)              :: used  !< C `bool`.
   endfunction ImGui_ImplSDL3_ProcessEvent

   function ImGui_ImplSDL3_KeyEventToImGuiKey(keycode, scancode) result(key) &
            bind(C, name='_Z33ImGui_ImplSDL3_KeyEventToImGuiKeyj12SDL_Scancode')
   !< ImGui_ImplSDL3_KeyEventToImGuiKey, imgui_impl_sdl3.cpp (C++ linkage).
   import :: c_int, c_int32_t
   implicit none
   integer(c_int32_t), value :: keycode  !< C `SDL_Keycode`.
   integer(c_int),     value :: scancode !< C `SDL_Scancode`.
   integer(c_int)            :: key      !< C `ImGuiKey`.
   endfunction ImGui_ImplSDL3_KeyEventToImGuiKey

   function SDL_SetHint(name, value) result(ok) bind(C, name='SDL_SetHint')
   !< SDL_SetHint, SDL_hints.h.
   import :: c_bool, c_char
   implicit none
   character(kind=c_char), intent(in) :: name(*)  !< C `const char*`.
   character(kind=c_char), intent(in) :: value(*) !< C `const char*`.
   logical(c_bool)                    :: ok       !< C `bool`.
   endfunction SDL_SetHint

   function SDL_Init(flags) result(ok) bind(C, name='SDL_Init')
   !< SDL_Init, SDL_init.h.
   import :: c_bool, c_int32_t
   implicit none
   integer(c_int32_t), value :: flags !< C `SDL_InitFlags`.
   logical(c_bool)           :: ok    !< C `bool`.
   endfunction SDL_Init

   subroutine SDL_Quit() bind(C, name='SDL_Quit')
   !< SDL_Quit, SDL_init.h.
   endsubroutine SDL_Quit

   function SDL_CreateWindow(title, w, h, flags) result(window) bind(C, name='SDL_CreateWindow')
   !< SDL_CreateWindow, SDL_video.h.
   import :: c_char, c_int, c_int64_t, c_ptr
   implicit none
   character(kind=c_char), intent(in) :: title(*) !< C `const char*`.
   integer(c_int),         value      :: w        !< C `int`.
   integer(c_int),         value      :: h        !< C `int`.
   integer(c_int64_t),     value      :: flags    !< C `SDL_WindowFlags`.
   type(c_ptr)                        :: window   !< C `SDL_Window*`.
   endfunction SDL_CreateWindow

   subroutine SDL_DestroyWindow(window) bind(C, name='SDL_DestroyWindow')
   !< SDL_DestroyWindow, SDL_video.h.
   import :: c_ptr
   implicit none
   type(c_ptr), value :: window !< C `SDL_Window*`.
   endsubroutine SDL_DestroyWindow

   function SDL_SetWindowSize(window, w, h) result(ok) bind(C, name='SDL_SetWindowSize')
   !< SDL_SetWindowSize, SDL_video.h.
   import :: c_bool, c_int, c_ptr
   implicit none
   type(c_ptr),    value :: window !< C `SDL_Window*`.
   integer(c_int), value :: w      !< C `int`.
   integer(c_int), value :: h      !< C `int`.
   logical(c_bool)       :: ok     !< C `bool`.
   endfunction SDL_SetWindowSize

   function SDL_ShowWindow(window) result(ok) bind(C, name='SDL_ShowWindow')
   !< SDL_ShowWindow, SDL_video.h.
   import :: c_bool, c_ptr
   implicit none
   type(c_ptr), value :: window !< C `SDL_Window*`.
   logical(c_bool)    :: ok     !< C `bool`.
   endfunction SDL_ShowWindow

   function SDL_SyncWindow(window) result(ok) bind(C, name='SDL_SyncWindow')
   !< SDL_SyncWindow, SDL_video.h.
   import :: c_bool, c_ptr
   implicit none
   type(c_ptr), value :: window !< C `SDL_Window*`.
   logical(c_bool)    :: ok     !< C `bool`.
   endfunction SDL_SyncWindow

   function SDL_GetWindowID(window) result(id) bind(C, name='SDL_GetWindowID')
   !< SDL_GetWindowID, SDL_video.h.
   import :: c_int32_t, c_ptr
   implicit none
   type(c_ptr), value :: window !< C `SDL_Window*`.
   integer(c_int32_t) :: id     !< C `SDL_WindowID`.
   endfunction SDL_GetWindowID

   function SDL_PollEvent(event) result(got) bind(C, name='SDL_PollEvent')
   !< SDL_PollEvent, SDL_events.h.
   import :: c_bool, sdl3_event
   implicit none
   type(sdl3_event), intent(out) :: event !< C `SDL_Event*`.
   logical(c_bool)               :: got   !< C `bool`.
   endfunction SDL_PollEvent

   function SDL_CursorVisible() result(visible) bind(C, name='SDL_CursorVisible')
   !< SDL_CursorVisible, SDL_mouse.h.
   import :: c_bool
   implicit none
   logical(c_bool) :: visible !< C `bool`.
   endfunction SDL_CursorVisible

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

   function igInputText(label, buf, buf_size, flags, callback, user_data) result(res) bind(C, name='igInputText')
   !< ImGui::InputText, imgui.h.
   import :: c_bool, c_char, c_funptr, c_int, c_ptr, c_size_t
   implicit none
   character(kind=c_char), intent(in)    :: label(*)  !< C `const char*`.
   character(kind=c_char), intent(inout) :: buf(*)    !< C `char*`.
   integer(c_size_t),      value         :: buf_size  !< C `size_t`.
   integer(c_int),         value         :: flags     !< C `ImGuiInputTextFlags`.
   type(c_funptr),         value         :: callback  !< C `ImGuiInputTextCallback`.
   type(c_ptr),            value         :: user_data !< C `void*`.
   logical(c_bool)                       :: res       !< Result, C `bool`.
   endfunction igInputText
endinterface

! ImGuiIO's members read (imgui.h 1.93, FIGURE's build: offsetof with the library's definitions, x86-64 and aarch64)
integer(int32), parameter :: IO_SIZE = 3080_int32       !< sizeof(ImGuiIO).
integer(int32), parameter :: O_CONFIG_FLAGS = 0_int32   !< ConfigFlags.
integer(int32), parameter :: O_DISPLAY_SIZE = 8_int32   !< DisplaySize.
integer(int32), parameter :: O_FB_SCALE = 16_int32      !< DisplayFramebufferScale.
integer(int32), parameter :: O_DELTA_TIME = 24_int32    !< DeltaTime.
integer(int32), parameter :: O_DRAW_CURSOR = 113_int32  !< MouseDrawCursor.
integer(int32), parameter :: O_BACKEND_DATA = 176_int32 !< BackendPlatformUserData.
integer(int32), parameter :: O_WANT_TEXT = 202_int32    !< WantTextInput.
integer(int32), parameter :: O_MOUSE_DELTA = 228_int32  !< MouseDelta.
integer(int32), parameter :: O_MOUSE_POS = 248_int32    !< MousePos.
integer(int32), parameter :: O_MOUSE_DOWN = 256_int32   !< MouseDown[5].
integer(int32), parameter :: O_WHEEL = 264_int32        !< MouseWheel.
integer(int32), parameter :: O_WHEEL_H = 268_int32      !< MouseWheelH.
integer(int32), parameter :: O_SOURCE = 272_int32       !< MouseSource.
integer(int32), parameter :: O_KEY_CTRL = 280_int32     !< KeyCtrl, KeyShift, KeyAlt, KeySuper.
integer(int32), parameter :: O_KEY_MODS = 284_int32     !< KeyMods.
integer(int32), parameter :: O_KEYS = 288_int32         !< KeysData[155], 16 bytes each.
integer(int32), parameter :: O_CLICKED_POS = 2780_int32 !< MouseClickedPos[5].
integer(int32), parameter :: O_CLICKED_TIME = 2824_int32 !< MouseClickedTime[5] (double).
integer(int32), parameter :: O_CLICKED = 2864_int32     !< MouseClicked[5].
integer(int32), parameter :: O_DBL_CLICKED = 2869_int32 !< MouseDoubleClicked[5].
integer(int32), parameter :: O_COUNT = 2874_int32       !< MouseClickedCount[5] (ImU16).
integer(int32), parameter :: O_LAST_COUNT = 2884_int32  !< MouseClickedLastCount[5] (ImU16).
integer(int32), parameter :: O_RELEASED = 2894_int32    !< MouseReleased[5].
integer(int32), parameter :: O_RELEASED_TIME = 2904_int32 !< MouseReleasedTime[5] (double).
integer(int32), parameter :: O_DURATION = 2956_int32    !< MouseDownDuration[5].
integer(int32), parameter :: O_DURATION_PREV = 2976_int32 !< MouseDownDurationPrev[5].
integer(int32), parameter :: O_DRAG_ABS = 2996_int32    !< MouseDragMaxDistanceAbs[5].
integer(int32), parameter :: O_DRAG_SQR = 3036_int32    !< MouseDragMaxDistanceSqr[5].
integer(int32), parameter :: O_FOCUS_LOST = 3060_int32  !< AppFocusLost.
integer(int32), parameter :: O_CHARS = 3064_int32       !< InputQueueCharacters (ImVector of 16-bit ImWchar).
! ImGui_ImplSDL3_Data's members read (imgui_impl_sdl3.cpp's struct, offsetof with the library's definitions)
integer(int32), parameter :: BD_SIZE = 304_int32         !< sizeof(ImGui_ImplSDL3_Data).
integer(int32), parameter :: B_WINDOW = 0_int32          !< Window.
integer(int32), parameter :: B_WINDOW_ID = 8_int32       !< WindowID.
integer(int32), parameter :: B_TIME = 24_int32           !< Time.
integer(int32), parameter :: B_MONITORS = 106_int32      !< WantUpdateMonitors.
integer(int32), parameter :: B_MOUSE_WINDOW = 160_int32  !< MouseWindowID.
integer(int32), parameter :: B_BUTTONS = 164_int32       !< MouseButtonsDown.
integer(int32), parameter :: B_CURSORS = 168_int32       !< MouseCursors[11].
integer(int32), parameter :: B_LAST_CURSOR = 256_int32   !< MouseLastCursor.
integer(int32), parameter :: B_LEAVE = 264_int32         !< MousePendingLeaveFrame.
integer(int32), parameter :: B_GLOBAL = 268_int32        !< MouseCanUseGlobalState.
integer(int32), parameter :: B_CAPTURE = 272_int32       !< MouseCaptureMode.
integer(int32), parameter :: B_GAMEPADS = 300_int32      !< WantUpdateGamepadsList.
! ImGuiViewport's members read (imgui.h 1.93 docking, offsetof with the library's definitions)
integer(int32), parameter :: VP_SIZE = 120_int32          !< sizeof(ImGuiViewport).
integer(int32), parameter :: V_HANDLE = 96_int32          !< PlatformHandle (the SDL window's ID).
integer(int32), parameter :: V_MOVE = 113_int32           !< PlatformRequestMove.
integer(int32), parameter :: V_RESIZE = 114_int32         !< PlatformRequestResize.
integer(int32), parameter :: V_CLOSE = 115_int32          !< PlatformRequestClose.
integer(int32), parameter :: NCHARS = 64_int32          !< Characters compared per frame at most.
integer(int32), parameter :: NB = IO_MOUSE_BUTTONS      !< Buttons.
integer(int32), parameter :: NV = 90_int32 + NCHARS + 4_int32 * IO_KEYS !< IO values compared per frame.
integer(int32), parameter :: NF = 200_int32             !< Frames.
integer(int32), parameter :: KEYS_ON = 42_int32         !< The first frame of the mapping table's keys.
integer(int32), parameter :: TEXT_ON = 126_int32        !< The frame the text field is focused.
integer(int32), parameter :: TEXT_OFF = 150_int32       !< The frame it is no longer drawn.
integer(int32), parameter :: OTHER = 999_int32          !< Another window's ID.
integer(int32), parameter :: X = SDL3_KEYCODE_EXTENDED  !< SDLK_SCANCODE_MASK.
integer(int32), parameter :: MOUSE = 0_int32            !< A mouse's SDL_MouseID.
integer(int32), parameter :: TOUCH = SDL3_TOUCH_MOUSEID !< A touch's.
integer(int32), parameter :: NK = 123_int32             !< The mapping table's entries.
integer(int32), parameter :: TABLE(2, NK) = reshape([ &  ! (keycode, scancode): the keypad (by scancode)
   X + 98, 98, X + 89, 89, X + 90, 90, X + 91, 91, X + 92, 92, X + 93, 93, X + 94, 94, X + 95, 95, X + 96, 96, &
   X + 97, 97, X + 99, 99, X + 84, 84, X + 85, 85, X + 86, 86, X + 87, 87, X + 88, 88, X + 103, 103,             &
   ! the keycodes (scancode 0, unknown)
   9, 0, X + 80, 0, X + 79, 0, X + 82, 0, X + 81, 0, X + 75, 0, X + 78, 0, X + 74, 0, X + 77, 0, X + 73, 0,     &
   127, 0, 8, 0, 32, 0, 13, 0, 27, 0, 44, 0, 46, 0, 59, 0, X + 57, 0, X + 71, 0, X + 83, 0, X + 70, 0, X + 72, 0, &
   X + 224, 0, X + 225, 0, X + 226, 0, X + 227, 0, X + 228, 0, X + 229, 0, X + 230, 0, X + 231, 0, X + 101, 0,   &
   48, 0, 49, 0, 50, 0, 51, 0, 52, 0, 53, 0, 54, 0, 55, 0, 56, 0, 57, 0,                                         &
   97, 0, 98, 0, 99, 0, 100, 0, 101, 0, 102, 0, 103, 0, 104, 0, 105, 0, 106, 0, 107, 0, 108, 0, 109, 0,          &
   110, 0, 111, 0, 112, 0, 113, 0, 114, 0, 115, 0, 116, 0, 117, 0, 118, 0, 119, 0, 120, 0, 121, 0, 122, 0,        &
   X + 58, 0, X + 59, 0, X + 60, 0, X + 61, 0, X + 62, 0, X + 63, 0, X + 64, 0, X + 65, 0, X + 66, 0, X + 67, 0, &
   X + 68, 0, X + 69, 0, X + 104, 0, X + 105, 0, X + 106, 0, X + 107, 0, X + 108, 0, X + 109, 0, X + 110, 0,    &
   X + 111, 0, X + 112, 0, X + 113, 0, X + 114, 0, X + 115, 0, X + 282, 0, X + 283, 0,                          &
   ! the punctuation by scancode, the keycode of another layout (not in the table)
   224, 53, 225, 45, 226, 46, 227, 47, 228, 48, 229, 100, 230, 49, 231, 51, 232, 52, 233, 54, 234, 55, 235, 56], &
   [2, NK]) !< Every entry of ImGui_ImplSDL3_KeyEventToImGuiKey's table, as an SDL key event gives it.
integer(int32), parameter :: NCOMBO = 9_int32           !< Modifier combinations.
integer(int32), parameter :: COMBOS(NCOMBO) = [0_int32, SDL3_KMOD_LCTRL, SDL3_KMOD_RSHIFT, SDL3_KMOD_LALT,          &
                                               SDL3_KMOD_RGUI, SDL3_KMOD_LCTRL + SDL3_KMOD_LSHIFT,                    &
                                               SDL3_KMOD_RCTRL + SDL3_KMOD_RALT, SDL3_KMOD_LSHIFT + SDL3_KMOD_LGUI,  &
                                               SDL3_KMOD_LCTRL + SDL3_KMOD_RSHIFT + SDL3_KMOD_RALT + SDL3_KMOD_LGUI]
                                                        !< The modifiers given with the table's keys.
type(app_object)              :: app           !< Application.
type(io_state)                :: b             !< B's IO.
type(sdl3_backend)            :: bd            !< B's backend.
type(c_ptr)                   :: window        !< The SDL window.
integer(int32)                :: window_id     !< Its ID.
type(c_ptr)                   :: io_ptr        !< Dear ImGui's IO.
integer(c_int8_t), pointer    :: raw(:)        !< Its bytes.
type(c_ptr)                   :: bd_ptr        !< Dear ImGui's backend data.
integer(c_int8_t), pointer    :: bdraw(:)      !< Its bytes.
integer(c_int8_t), pointer    :: vpraw(:)      !< The main viewport's bytes.
type(sdl3_event), target      :: ev            !< The event being built.
character(kind=c_char), target :: tev(128)     !< A text event's text.
real(real64)                  :: va(NV), vb(NV) !< Dear ImGui's values, B's, this frame.
character(len=32)             :: vname(NV)     !< Each value's name.
character(kind=c_char)        :: tbuf(64)      !< The text field's buffer.
integer(int32)                :: f, i          !< Frame, counter.
integer(int32)                :: nbad          !< IO values differing (all frames).
integer(int64)                :: ncmp          !< IO values compared.
integer(int32)                :: nret, nused, nunused !< Return values differing, events used, events not used.
integer(int32)                :: nframe_bad    !< New-frame values differing (all frames).
integer(int32)                :: nevent_bad    !< Backend states differing after an event (all events).
integer(int32)                :: nwant         !< Frames with WantTextInput.
integer(int32)                :: nleave        !< Frames the mouse was gone after a leave.
integer(int32)                :: nhidden       !< Frames the OS cursor was hidden.
integer(int32)                :: nclock        !< Frames whose counter did not advance.
integer(int32)                :: nresized      !< Frames with the resized display.
integer(int32)                :: nreal         !< SDL's own events given.
integer(int32)                :: nmap_bad      !< Key mappings differing.
integer(int32)                :: nkeys_seen    !< Table keys seen down in B's IO.
logical                       :: key_seen(NK)  !< Each table key seen down.
logical                       :: layout_ok     !< The bind(C) types are SDL's.
logical                       :: init_ok       !< The backends' states agree after init.
logical                       :: alone_ok      !< B's paths the offscreen driver cannot reach.
logical                       :: cursor_visible !< B's view of the OS cursor.
logical                       :: draw_cursor   !< MouseDrawCursor set for the next frame.
logical                       :: no_change     !< ImGuiConfigFlags_NoMouseCursorChange set for the next frame.
integer(int32)                :: cursor        !< The cursor of the frame (GetMouseCursor).
logical                       :: test_passed(7) !< Layout, mapping, init, returns, frames, IO, reach.
real(c_float)                 :: dt            !< The frame's time.
logical                       :: want_text     !< WantTextInput this frame.

call app%init_headless(640_int32, 480_int32)
do i = 1_int32, 3_int32
   if (.not. app%next_frame()) error stop 'figure_test_ui_sdl3: next_frame returned false headless'
enddo
io_ptr = igGetIO_Nil()
call c_f_pointer(io_ptr, raw, [IO_SIZE])
if (.not. SDL_SetHint('SDL_VIDEO_DRIVER' // c_null_char, 'offscreen' // c_null_char)) &
   error stop 'figure_test_ui_sdl3: SDL_SetHint failed'
if (.not. SDL_Init(32_c_int32_t)) error stop 'figure_test_ui_sdl3: SDL_Init (video, offscreen) failed'
window = SDL_CreateWindow('figure_test_ui_sdl3' // c_null_char, 640_c_int, 480_c_int, 8_c_int64_t) ! hidden
if (.not. c_associated(window)) error stop 'figure_test_ui_sdl3: SDL_CreateWindow failed'
window_id = int(SDL_GetWindowID(window), int32)
if (.not. ImGui_ImplSDL3_InitForOther(window)) error stop 'figure_test_ui_sdl3: ImGui_ImplSDL3_InitForOther failed'
bd_ptr = transfer(raw(O_BACKEND_DATA + 1:O_BACKEND_DATA + 8), bd_ptr)
call c_f_pointer(bd_ptr, bdraw, [BD_SIZE])
call c_f_pointer(igGetMainViewport(), vpraw, [VP_SIZE])
call sdl3_init_for_window(bd, window)
init_ok = check_init()
layout_ok = check_layout()
nmap_bad = check_mapping()
alone_ok = check_alone()
call names()
b%time = igGetTime() ! the frames before: B's time starts where Dear ImGui's is
cursor_visible = SDL_CursorVisible()
draw_cursor = .false.
no_change = .false.
tbuf = c_null_char
nbad = 0_int32
ncmp = 0_int64
nret = 0_int32
nused = 0_int32
nunused = 0_int32
nframe_bad = 0_int32
nevent_bad = 0_int32
nwant = 0_int32
nleave = 0_int32
nhidden = 0_int32
nclock = 0_int32
nresized = 0_int32
nreal = 0_int32
key_seen = .false.
do f = 1_int32, NF
   call inject(f)
   call backend_frames(f)
   call io_end_frame(b)
   call sdl3_end_frame(bd)
   if (.not. app%next_frame()) error stop 'figure_test_ui_sdl3: next_frame returned false headless'
   call event_value('end of frame', 'PlatformRequestMove', l2i(bd%request_move), l2i(vpraw(V_MOVE + 1) /= 0_c_int8_t))
   call event_value('end of frame', 'PlatformRequestResize', l2i(bd%request_resize), &
                    l2i(vpraw(V_RESIZE + 1) /= 0_c_int8_t))
   call event_value('end of frame', 'PlatformRequestClose', l2i(bd%request_close), &
                    l2i(vpraw(V_CLOSE + 1) /= 0_c_int8_t))
   dt = rd_f32(O_DELTA_TIME)
   want_text = rd_bool(O_WANT_TEXT)
   if (want_text) nwant = nwant + 1_int32
   call io_new_frame(b, dt, want_text_input=want_text)
   call snapshot_imgui(va)
   call snapshot_b(b, vb)
   do i = 1_int32, NV
      ncmp = ncmp + 1_int64
      if (va(i) == vb(i)) cycle
      nbad = nbad + 1_int32
      if (nbad <= 20_int32) write(output_unit, '(A,I0,A,A,A,ES24.16,A,ES24.16)') 'frame ', f, ': ', trim(vname(i)), &
                                                                                ' Dear ImGui', va(i), ', B', vb(i)
   enddo
   do i = 1_int32, NK
      if (.not. key_seen(i)) key_seen(i) = b%key_down(sdl3_key_to_imgui(TABLE(1, i), TABLE(2, i)) - 512_int32)
   enddo
   call draw(f)
enddo
nkeys_seen = count(key_seen)
call sdl3_shutdown(bd)
call ImGui_ImplSDL3_Shutdown()
call SDL_DestroyWindow(window)
call SDL_Quit()
call app%destroy()
test_passed(1) = layout_ok
test_passed(2) = nmap_bad == 0_int32
test_passed(3) = init_ok .and. alone_ok
test_passed(4) = nret == 0_int32 .and. nused >= 200_int32 .and. nunused >= 15_int32
test_passed(5) = nframe_bad == 0_int32 .and. nevent_bad == 0_int32
test_passed(6) = nbad == 0_int32
test_passed(7) = nwant >= 15_int32 .and. nleave >= 1_int32 .and. nhidden >= 3_int32 .and. nclock >= 2_int32 .and. &
                 nresized >= 3_int32 .and. nreal >= 3_int32 .and. nkeys_seen == NK

write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_sdl3: frames ', NF, ', IO values compared ', ncmp, &
                                                 ', differing ', nbad, ', new-frame values differing ', nframe_bad, &
                                                 ', key mappings differing ', nmap_bad
write(output_unit, '(A,I0)') 'figure_test_ui_sdl3: backend values differing after an event ', nevent_bad
write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_sdl3: events used ', nused, ', not used ', nunused, &
                                                 ', return values differing ', nret, ', of them SDL''s own ', nreal, &
                                                 ', table keys seen down ', nkeys_seen
write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_sdl3: frames wanting text ', nwant, &
                                                 ', with the mouse gone after a leave ', nleave, &
                                                 ', with the cursor hidden ', nhidden, ', with a stalled counter ', &
                                                 nclock, ', with the display resized ', nresized
write(output_unit, '(A,*(L2))') 'figure_test_ui_sdl3 checks:', test_passed
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed)
if (.not. all(test_passed)) error stop 1

contains
   ! the script

   subroutine inject(f)
   !< The events given before frame `f`, to both backends.
   integer(int32), intent(in) :: f !< Frame.
   integer(int32)             :: j, k, m !< Pair, entry, modifiers.

   select case (f)
   ! the mouse
   case (1)
      call e_motion(100.7_c_float, 50.2_c_float, MOUSE, window_id)
      call e_motion(5.0_c_float, 5.0_c_float, MOUSE, OTHER) ! another window's: not used
   case (2)
      call e_motion(100.2_c_float, 50.9_c_float, MOUSE, window_id) ! floored to the same
   case (3)
      call e_button(1, .true., MOUSE, window_id)
   case (4)
      call e_button(1, .false., MOUSE, window_id)
   case (6)
      call e_button(1, .true., MOUSE, window_id) ! a triple click, trickled
      call e_button(1, .false., MOUSE, window_id)
      call e_button(1, .true., MOUSE, window_id)
      call e_button(1, .false., MOUSE, window_id)
   case (12)
      call e_button(3, .true., MOUSE, window_id) ! a drag with the right button (SDL's 3)
   case (13)
      call e_motion(200.0_c_float, 210.0_c_float, MOUSE, window_id)
   case (14)
      call e_motion(190.25_c_float, 230.75_c_float, MOUSE, window_id)
   case (15)
      call e_button(3, .false., MOUSE, window_id)
   case (16)
      call e_button(2, .true., MOUSE, window_id) ! the middle and the extra buttons
      call e_button(4, .true., MOUSE, window_id)
      call e_button(5, .true., MOUSE, window_id)
   case (18)
      call e_button(2, .false., MOUSE, window_id)
      call e_button(4, .false., MOUSE, window_id)
      call e_button(5, .false., MOUSE, window_id)
      call e_button(6, .true., MOUSE, window_id)  ! not a button of Dear ImGui's: not used
      call e_button(0, .true., MOUSE, window_id)  ! neither
      call e_button(1, .true., MOUSE, OTHER)      ! another window's
   case (20)
      call e_wheel(1.0_c_float, 0.0_c_float, MOUSE, window_id) ! horizontal: the sign flipped
      call e_wheel(0.0_c_float, 0.5_c_float, MOUSE, window_id)
      call e_wheel(-0.25_c_float, -1.75_c_float, MOUSE, window_id)
   case (21)
      call e_wheel(0.1_c_float, -0.3_c_float, MOUSE, window_id) ! fractions
      call e_wheel(0.0_c_float, 0.0_c_float, MOUSE, window_id)  ! used, then dropped by the IO
   case (22)
      call e_wheel(0.5_c_float, 0.5_c_float, MOUSE, OTHER)
      call e_wheel(-2.0_c_float, 3.0_c_float, TOUCH, window_id)
   case (24)
      call e_motion(60.0_c_float, 70.0_c_float, TOUCH, window_id) ! a touch: the press waits a frame
      call e_button(1, .true., TOUCH, window_id)
   case (26)
      call e_button(1, .false., TOUCH, window_id)
      call e_motion(61.0_c_float, 70.0_c_float, MOUSE, window_id)
   ! the mouse leaving and entering
   case (28)
      call e_window(SDL3_EVENT_WINDOW_MOUSE_LEAVE, window_id) ! applied at this frame's new frame
   case (30)
      call e_motion(30.0_c_float, 30.0_c_float, MOUSE, window_id)
   case (31)
      call e_window(SDL3_EVENT_WINDOW_MOUSE_ENTER, window_id)
   case (32)
      call e_button(1, .true., MOUSE, window_id)
   case (33)
      call e_window(SDL3_EVENT_WINDOW_MOUSE_LEAVE, window_id) ! a button down: not applied, then too late
   case (35)
      call e_button(1, .false., MOUSE, window_id)
   case (38)
      call e_window(SDL3_EVENT_WINDOW_MOUSE_LEAVE, window_id)
   case (39)
      call e_window(SDL3_EVENT_WINDOW_MOUSE_ENTER, OTHER)
      call e_window(SDL3_EVENT_WINDOW_MOUSE_LEAVE, OTHER)
   case (40)
      call e_motion(40.0_c_float, 40.0_c_float, MOUSE, window_id)
      call e_window(SDL3_EVENT_WINDOW_MOUSE_ENTER, window_id)
   ! the mapping table's keys, two at a time, the previous two released
   case (KEYS_ON:KEYS_ON + (NK + 1) / 2)
      j = f - KEYS_ON
      m = COMBOS(mod(j, NCOMBO) + 1_int32)
      do k = 2_int32 * j - 1_int32, 2_int32 * j
         if (k >= 1_int32 .and. k <= NK) call e_key(TABLE(1, k), TABLE(2, k), m, .false., .false., window_id)
      enddo
      do k = 2_int32 * j + 1_int32, 2_int32 * j + 2_int32
         if (k <= NK) call e_key(TABLE(1, k), TABLE(2, k), m, .true., .false., window_id)
      enddo
      if (mod(j, 5_int32) == 0_int32 .and. 2_int32 * j + 1_int32 <= NK) &
         call e_key(TABLE(1, 2 * j + 1), TABLE(2, 2 * j + 1), m, .true., .true., window_id) ! a repeat
   case (106)
      call e_key(233, 0, SDL3_KMOD_LSHIFT, .true., .false., window_id) ! unmapped: only the modifiers
      call e_key(97, 4, 0, .true., .false., OTHER)
   case (107)
      call e_key(233, 0, 0, .false., .false., window_id)
   ! text, no text field
   case (110)
      call e_text('a', window_id)
      call e_text('h' // achar(195) // achar(169) // 'llo ' // achar(226) // achar(130) // achar(172) //            &
                  achar(240) // achar(159) // achar(152) // achar(128) // achar(195) // 'x' // achar(128) //       &
                  achar(237) // achar(160) // achar(128) // achar(224) // achar(129) // achar(129) // achar(226) // &
                  achar(130), window_id)
      call e_text('z', OTHER)
   case (111)
      call e_text('1', window_id) ! a character, a move (cuts), a character
      call e_motion(62.0_c_float, 71.0_c_float, MOUSE, window_id)
      call e_text('2', window_id)
   case (112)
      call e_type(SDL3_EVENT_TEXT_EDITING, window_id)
   ! the focus
   case (115)
      call e_key(107, 14, 0, .true., .false., window_id)
      call e_button(3, .true., MOUSE, window_id)
   case (117)
      call e_window(SDL3_EVENT_WINDOW_FOCUS_LOST, window_id) ! every key and button released
   case (118)
      call e_window(SDL3_EVENT_WINDOW_FOCUS_LOST, window_id) ! dropped
      call e_window(SDL3_EVENT_WINDOW_FOCUS_GAINED, OTHER)
   case (119)
      call e_window(SDL3_EVENT_WINDOW_FOCUS_GAINED, window_id)
      call e_window(SDL3_EVENT_WINDOW_FOCUS_LOST, window_id)
      call e_window(SDL3_EVENT_WINDOW_FOCUS_GAINED, window_id)
   case (120)
      call e_key(107, 14, 0, .false., .false., window_id)
      call e_button(3, .false., MOUSE, window_id)
   ! other events
   case (122)
      call e_type(SDL3_EVENT_DISPLAY_ORIENTATION, 1)
      call e_type(SDL3_EVENT_DISPLAY_ADDED, 1)
      call e_type(SDL3_EVENT_DISPLAY_REMOVED, 1)
      call e_type(SDL3_EVENT_DISPLAY_MOVED, 1)
      call e_type(SDL3_EVENT_DISPLAY_CONTENT_SCALE_CHANGED, 1)
      call e_type(SDL3_EVENT_DISPLAY_USABLE_BOUNDS_CHANGED, 1)
      call e_type(SDL3_EVENT_GAMEPAD_ADDED, 1)
      call e_type(SDL3_EVENT_GAMEPAD_REMOVED, 1)
      call e_type(SDL3_EVENT_QUIT, 0)
      call e_type(39321, window_id) ! an unknown type
   case (123)
      call e_window(SDL3_EVENT_WINDOW_CLOSE_REQUESTED, window_id)
      call e_window(SDL3_EVENT_WINDOW_MOVED, window_id)
      call e_window(SDL3_EVENT_WINDOW_RESIZED, window_id)
      call e_window(SDL3_EVENT_WINDOW_CLOSE_REQUESTED, OTHER)
      call e_window(SDL3_EVENT_WINDOW_MOVED, OTHER)
      call e_window(SDL3_EVENT_WINDOW_RESIZED, OTHER)
   ! a text field active: keys and characters interleaved
   case (130)
      call e_key(97, 4, 0, .true., .false., window_id)
      call e_text('a', window_id)
      call e_key(97, 4, 0, .false., .false., window_id)
      call e_key(98, 5, 0, .true., .false., window_id)
      call e_text('b', window_id)
      call e_key(98, 5, 0, .false., .false., window_id)
   case (134)
      call e_text('x', window_id) ! a character, then a key typing none (cut)
      call e_key(X + 80, 80, 0, .true., .false., window_id)
      call e_key(X + 80, 80, 0, .false., .false., window_id)
      call e_text('y', window_id)
   case (138)
      call e_key(X + 79, 79, 0, .true., .false., window_id) ! a key typing none, then a character (cut)
      call e_text('z', window_id)
      call e_key(X + 79, 79, 0, .false., .false., window_id)
   case (142)
      call e_key(X + 224, 224, SDL3_KMOD_LCTRL, .true., .false., window_id) ! ctrl+k types none
      call e_text('k', window_id)
      call e_key(107, 14, SDL3_KMOD_LCTRL, .true., .false., window_id)
      call e_key(107, 14, SDL3_KMOD_LCTRL, .false., .false., window_id)
      call e_text('l', window_id)
   case (144)
      call e_key(X + 224, 224, 0, .false., .false., window_id)
   case (146)
      call e_key(X + 225, 225, SDL3_KMOD_LSHIFT, .true., .false., window_id)
      call e_key(97, 4, SDL3_KMOD_LSHIFT, .true., .false., window_id)
      call e_text('A' // achar(195) // achar(137), window_id)
      call e_key(97, 4, SDL3_KMOD_LSHIFT, .false., .false., window_id)
      call e_key(X + 225, 225, 0, .false., .false., window_id)
   ! SDL's own events: a resize, a show (the focus and the mouse come), a resize back
   case (155)
      if (SDL_SetWindowSize(window, 800_c_int, 600_c_int)) continue
      if (SDL_ShowWindow(window)) continue
      if (SDL_SyncWindow(window)) continue
      call e_poll()
   case (158)
      if (SDL_SetWindowSize(window, 640_c_int, 480_c_int)) continue
      if (SDL_SyncWindow(window)) continue
      call e_poll()
   ! the cursor (see draw: None at 163-164, Hand at 165-166)
   case (168)
      draw_cursor = .true. ! the core draws it: hidden
   case (170)
      draw_cursor = .false.
   case (172)
      no_change = .true. ! nothing done, with None (drawn at 171-173)
   case (175)
      no_change = .false.
   ! the clock
   case (180)
      call bd_set_i64(B_TIME, bd%time + 1000000000000_int64) ! ahead: the counter does not advance
      bd%time = bd%time + 1000000000000_int64
   case (184)
      bd%time = int(SDL_GetPerformanceCounter(), int64) - 1000_int64 ! back to the counter
      call bd_set_i64(B_TIME, bd%time)
   case (190)
      call e_motion(300.0_c_float, 200.0_c_float, MOUSE, window_id)
      call e_wheel(0.0_c_float, -1.0_c_float, MOUSE, window_id)
   case default
   endselect
   if (draw_cursor) then
      raw(O_DRAW_CURSOR + 1) = 1_c_int8_t
   else
      raw(O_DRAW_CURSOR + 1) = 0_c_int8_t
   endif
   if (no_change) then
      call wr_i32(O_CONFIG_FLAGS, ior(rd_i32(O_CONFIG_FLAGS), int(ImGuiConfigFlags_NoMouseCursorChange, int32)))
   else
      call wr_i32(O_CONFIG_FLAGS, iand(rd_i32(O_CONFIG_FLAGS), not(int(ImGuiConfigFlags_NoMouseCursorChange, int32))))
   endif
   endsubroutine inject

   subroutine draw(f)
   !< Frame `f`'s window: the text field, the cursor asked for.
   integer(int32), intent(in) :: f !< Frame.

   call igSetNextWindowPos(im_vec2(400.0_c_float, 300.0_c_float), 0_c_int, im_vec2(0.0_c_float, 0.0_c_float))
   if (igBegin('sdl3 window' // c_null_char, c_null_ptr, 0_c_int)) then
      if (f >= TEXT_ON .and. f < TEXT_OFF) then
         if (f == TEXT_ON) call igSetKeyboardFocusHere(0_c_int)
         if (igInputText('text' // c_null_char, tbuf, int(size(tbuf), c_size_t), 0_c_int, c_null_funptr, &
                         c_null_ptr)) continue
      endif
   endif
   call igEnd()
   if (f == 163_int32 .or. f == 164_int32 .or. (f >= 171_int32 .and. f <= 173_int32)) &
      call igSetMouseCursor(ImGuiMouseCursor_None)
   if (f == 165_int32 .or. f == 166_int32) call igSetMouseCursor(ImGuiMouseCursor_Hand)
   endsubroutine draw

   subroutine backend_frames(f)
   !< Both backends' new frames, compared: the display, the time step, the backends' states, the OS cursor.
   integer(int32), intent(in) :: f       !< Frame.
   type(sdl3_frame_input)     :: frame   !< The window's state for B.
   real(c_float)              :: ds(2)   !< B's display size.
   real(c_float)              :: fs(2)   !< B's framebuffer scale.
   real(c_float)              :: bdt     !< B's time step.
   real(c_float)              :: adt     !< Dear ImGui's backend's.
   integer(int32)             :: hide    !< B's cursor decision.
   integer(int32)             :: set_cur !< B's cursor to set.
   integer(int32)             :: k, last !< Cursor, the backend's last.
   integer(int64)             :: t       !< The backend's counter.

   cursor = int(igGetMouseCursor(), int32)
   call ImGui_ImplSDL3_NewFrame()
   adt = rd_f32(O_DELTA_TIME)
   t = bd_i64(B_TIME)
   call sdl3_query_frame(bd, frame)
   frame%counter = min(frame%counter, t)
   call sdl3_new_frame(bd, b, frame, int(igGetFrameCount(), int32), ds, fs, bdt)
   call sdl3_mouse_cursor(bd, cursor, rd_bool(O_DRAW_CURSOR), &
                          iand(rd_i32(O_CONFIG_FLAGS), int(ImGuiConfigFlags_NoMouseCursorChange, int32)) /= 0_int32, &
                          hide, set_cur)
   if (hide == 1_int32) cursor_visible = .false.
   if (hide == 0_int32) cursor_visible = .true.
   if (.not. cursor_visible) nhidden = nhidden + 1_int32
   if (adt == 1.0_c_float / real(bd%frequency, c_float) .and. f > 1_int32) nclock = nclock + 1_int32
   if (ds(1) == 800.0_c_float) nresized = nresized + 1_int32
   if (.not. io_mouse_pos_valid(b%mouse_pos(1), b%mouse_pos(2)) .and. f > 28_int32 .and. f < 41_int32) &
      nleave = nleave + 1_int32
   last = -1_int32
   do k = 0_int32, int(ImGuiMouseCursor_COUNT, int32) - 1_int32
      if (bd_i64(B_LAST_CURSOR) /= 0_int64 .and. bd_i64(B_LAST_CURSOR) == bd_i64(B_CURSORS + 8_int32 * k)) last = k
   enddo
   call frame_value(f, 'DisplaySize.x', real(ds(1), real64), real(rd_f32(O_DISPLAY_SIZE), real64))
   call frame_value(f, 'DisplaySize.y', real(ds(2), real64), real(rd_f32(O_DISPLAY_SIZE + 4_int32), real64))
   call frame_value(f, 'DisplayFramebufferScale.x', real(fs(1), real64), real(rd_f32(O_FB_SCALE), real64))
   call frame_value(f, 'DisplayFramebufferScale.y', real(fs(2), real64), real(rd_f32(O_FB_SCALE + 4_int32), real64))
   call frame_value(f, 'DeltaTime', real(bdt, real64), real(adt, real64))
   call frame_value(f, 'Time', real(bd%time, real64), real(t, real64))
   call frame_value(f, 'WindowID', real(bd%window_id, real64), real(bd_i32(B_WINDOW_ID), real64))
   call frame_value(f, 'MouseWindowID', real(bd%mouse_window_id, real64), real(bd_i32(B_MOUSE_WINDOW), real64))
   call frame_value(f, 'MouseButtonsDown', real(bd%mouse_buttons_down, real64), real(bd_i32(B_BUTTONS), real64))
   call frame_value(f, 'MousePendingLeaveFrame', real(bd%mouse_pending_leave_frame, real64), &
                    real(bd_i32(B_LEAVE), real64))
   call frame_value(f, 'WantUpdateMonitors', b2r(bd%want_update_monitors), b2r(bdraw(B_MONITORS + 1) /= 0_c_int8_t))
   call frame_value(f, 'WantUpdateGamepadsList', b2r(bd%want_update_gamepads_list), &
                    b2r(bdraw(B_GAMEPADS + 1) /= 0_c_int8_t))
   call frame_value(f, 'MouseCaptureMode', real(bd%mouse_capture_mode, real64), real(bd_i32(B_CAPTURE), real64))
   call frame_value(f, 'MouseLastCursor', real(bd%last_cursor, real64), real(last, real64))
   call frame_value(f, 'SDL_CursorVisible', b2r(cursor_visible), b2r(logical(SDL_CursorVisible())))
   endsubroutine backend_frames

   subroutine frame_value(f, name, vb_, va_)
   !< A new-frame value compared, reported when it differs.
   integer(int32),   intent(in) :: f    !< Frame.
   character(len=*), intent(in) :: name !< Name.
   real(real64),     intent(in) :: vb_  !< B's.
   real(real64),     intent(in) :: va_  !< Dear ImGui's backend's.

   if (vb_ == va_) return
   nframe_bad = nframe_bad + 1_int32
   if (nframe_bad <= 20_int32) write(output_unit, '(A,I0,A,A,A,ES24.16,A,ES24.16)') 'frame ', f, ': ', name, &
                                                                                   ' Dear ImGui', va_, ', B', vb_
   endsubroutine frame_value

   ! the events

   subroutine give(what)
   !< The event built in `ev` given to both backends, their return values compared.
   character(len=*), intent(in) :: what !< What it is (reported when they differ).
   logical                      :: ra   !< Dear ImGui's backend's return value.
   logical                      :: rb   !< B's.

   ra = ImGui_ImplSDL3_ProcessEvent(ev)
   rb = sdl3_process_event(bd, b, ev, int(igGetFrameCount(), int32))
   if (ra) then
      nused = nused + 1_int32
   else
      nunused = nunused + 1_int32
   endif
   call event_value(what, 'MouseWindowID', bd%mouse_window_id, bd_i32(B_MOUSE_WINDOW))
   call event_value(what, 'MouseButtonsDown', bd%mouse_buttons_down, bd_i32(B_BUTTONS))
   call event_value(what, 'MousePendingLeaveFrame', bd%mouse_pending_leave_frame, bd_i32(B_LEAVE))
   call event_value(what, 'WantUpdateMonitors', l2i(bd%want_update_monitors), l2i(bdraw(B_MONITORS + 1) /= 0_c_int8_t))
   call event_value(what, 'WantUpdateGamepadsList', l2i(bd%want_update_gamepads_list), &
                    l2i(bdraw(B_GAMEPADS + 1) /= 0_c_int8_t))
   call event_value(what, 'PlatformRequestMove', l2i(bd%request_move), l2i(vpraw(V_MOVE + 1) /= 0_c_int8_t))
   call event_value(what, 'PlatformRequestResize', l2i(bd%request_resize), l2i(vpraw(V_RESIZE + 1) /= 0_c_int8_t))
   call event_value(what, 'PlatformRequestClose', l2i(bd%request_close), l2i(vpraw(V_CLOSE + 1) /= 0_c_int8_t))
   if (ra .eqv. rb) return
   nret = nret + 1_int32
   if (nret <= 10_int32) write(output_unit, '(A,A,A,I0,A,L1,A,L1)') 'event ', what, ' (type ', ev%type, &
                                                                   '): Dear ImGui', ra, ', B', rb
   endsubroutine give

   subroutine event_value(what, name, vb_, va_)
   !< A backend value compared right after an event, reported when it differs.
   character(len=*), intent(in) :: what !< The event.
   character(len=*), intent(in) :: name !< The value's name.
   integer(int32),   intent(in) :: vb_  !< B's.
   integer(int32),   intent(in) :: va_  !< Dear ImGui's backend's.

   if (vb_ == va_) return
   nevent_bad = nevent_bad + 1_int32
   if (nevent_bad <= 20_int32) write(output_unit, '(A,I0,A,A,A,A,A,I0,A,I0)') 'frame ', f, ', event ', what, ': ', &
                                                                             name, ' Dear ImGui ', va_, ', B ', vb_
   endsubroutine event_value

   subroutine clear_event(kind)
   !< `ev` cleared, of a type.
   integer(int32), intent(in) :: kind !< Event type.

   ev%type = kind
   ev%reserved = 0_c_int32_t
   ev%timestamp = 0_c_int64_t
   ev%padding = 0_c_int64_t
   endsubroutine clear_event

   subroutine e_motion(x, y, which, win)
   !< A mouse move.
   real(c_float),  intent(in)             :: x, y  !< Position [pixels].
   integer(int32), intent(in)             :: which !< SDL_MouseID.
   integer(int32), intent(in)             :: win   !< Window.
   type(sdl3_mouse_motion_event), pointer :: m     !< The event as a move.

   call clear_event(SDL3_EVENT_MOUSE_MOTION)
   call c_f_pointer(c_loc(ev), m)
   m%window_id = win
   m%which = which
   m%x = x
   m%y = y
   m%xrel = 1.0_c_float
   m%yrel = -1.0_c_float
   call give('motion')
   endsubroutine e_motion

   subroutine e_button(button, down, which, win)
   !< A mouse button (SDL's numbering).
   integer,        intent(in)             :: button !< SDL button.
   logical,        intent(in)             :: down   !< Pressed.
   integer(int32), intent(in)             :: which  !< SDL_MouseID.
   integer(int32), intent(in)             :: win    !< Window.
   type(sdl3_mouse_button_event), pointer :: m      !< The event as a button.

   call clear_event(merge(SDL3_EVENT_MOUSE_BUTTON_DOWN, SDL3_EVENT_MOUSE_BUTTON_UP, down))
   call c_f_pointer(c_loc(ev), m)
   m%window_id = win
   m%which = which
   m%button = int(button, c_int8_t)
   m%down = logical(down, c_bool)
   m%clicks = 1_c_int8_t
   m%x = 10.0_c_float
   m%y = 20.0_c_float
   call give('button')
   endsubroutine e_button

   subroutine e_wheel(x, y, which, win)
   !< A wheel.
   real(c_float),  intent(in)            :: x, y  !< Amounts.
   integer(int32), intent(in)            :: which !< SDL_MouseID.
   integer(int32), intent(in)            :: win   !< Window.
   type(sdl3_mouse_wheel_event), pointer :: m     !< The event as a wheel.

   call clear_event(SDL3_EVENT_MOUSE_WHEEL)
   call c_f_pointer(c_loc(ev), m)
   m%window_id = win
   m%which = which
   m%x = x
   m%y = y
   m%integer_x = int(x, c_int32_t)
   m%integer_y = int(y, c_int32_t)
   call give('wheel')
   endsubroutine e_wheel

   subroutine e_key(keycode, scancode, mods, down, repeat, win)
   !< A key.
   integer,        intent(in)         :: keycode  !< SDL_Keycode.
   integer,        intent(in)         :: scancode !< SDL_Scancode.
   integer,        intent(in)         :: mods     !< SDL_Keymod.
   logical,        intent(in)         :: down     !< Pressed.
   logical,        intent(in)         :: repeat   !< A repeat.
   integer(int32), intent(in)         :: win      !< Window.
   type(sdl3_keyboard_event), pointer :: k        !< The event as a key.

   call clear_event(merge(SDL3_EVENT_KEY_DOWN, SDL3_EVENT_KEY_UP, down))
   call c_f_pointer(c_loc(ev), k)
   k%window_id = win
   k%which = 1_c_int32_t
   k%scancode = int(scancode, c_int32_t)
   k%key = int(keycode, c_int32_t)
   k%mod = int(mods, c_int16_t)
   k%raw = int(scancode, c_int16_t)
   k%down = logical(down, c_bool)
   k%repeat = logical(repeat, c_bool)
   call give('key')
   endsubroutine e_key

   subroutine e_text(s, win)
   !< UTF-8 text.
   character(len=*), intent(in)         :: s   !< Text.
   integer(int32),   intent(in)         :: win !< Window.
   type(sdl3_text_input_event), pointer :: t   !< The event as text.
   integer(int32)                       :: j   !< Byte.

   do j = 1_int32, len(s, kind=int32)
      tev(j) = s(j:j)
   enddo
   tev(len(s) + 1) = c_null_char
   call clear_event(SDL3_EVENT_TEXT_INPUT)
   call c_f_pointer(c_loc(ev), t)
   t%window_id = win
   t%text = c_loc(tev)
   call give('text')
   endsubroutine e_text

   subroutine e_window(kind, win)
   !< A window's event.
   integer(int32), intent(in)       :: kind !< Event type.
   integer(int32), intent(in)       :: win  !< Window.
   type(sdl3_window_event), pointer :: w    !< The event as a window's.

   call clear_event(kind)
   call c_f_pointer(c_loc(ev), w)
   w%window_id = win
   w%data1 = 3_c_int32_t
   w%data2 = 4_c_int32_t
   call give('window')
   endsubroutine e_window

   subroutine e_type(kind, id)
   !< An event of a type, its first field after the head (window or display ID) set.
   integer(int32), intent(in)       :: kind !< Event type.
   integer(int32), intent(in)       :: id   !< ID.
   type(sdl3_window_event), pointer :: w    !< The event as a window's (the same head and ID).

   call clear_event(kind)
   call c_f_pointer(c_loc(ev), w)
   w%window_id = id
   call give('other')
   endsubroutine e_type

   subroutine e_poll()
   !< SDL's own events, polled and given to both.

   do while (SDL_PollEvent(ev))
      nreal = nreal + 1_int32
      call give('SDL''s')
   enddo
   endsubroutine e_poll

   ! one-time checks

   function check_layout() result(ok)
   !< The bind(C) types' sizes and members' offsets equal SDL 3.4's (sizeof, offsetof of include/SDL3).
   logical                               :: ok !< All equal.
   type(sdl3_event),              target :: e  !< SDL_Event.
   type(sdl3_window_event),       target :: w  !< SDL_WindowEvent.
   type(sdl3_keyboard_event),     target :: k  !< SDL_KeyboardEvent.
   type(sdl3_text_input_event),   target :: t  !< SDL_TextInputEvent.
   type(sdl3_mouse_motion_event), target :: m  !< SDL_MouseMotionEvent.
   type(sdl3_mouse_button_event), target :: bt !< SDL_MouseButtonEvent.
   type(sdl3_mouse_wheel_event),  target :: wh !< SDL_MouseWheelEvent.

   ok = .true.
   call expect(ok, 'sizeof(SDL_Event)', int(c_sizeof(e), int32), 128_int32)
   call expect(ok, 'sizeof(SDL_WindowEvent)', int(c_sizeof(w), int32), 32_int32)
   call expect(ok, 'sizeof(SDL_KeyboardEvent)', int(c_sizeof(k), int32), 40_int32)
   call expect(ok, 'sizeof(SDL_TextInputEvent)', int(c_sizeof(t), int32), 32_int32)
   call expect(ok, 'sizeof(SDL_MouseMotionEvent)', int(c_sizeof(m), int32), 48_int32)
   call expect(ok, 'sizeof(SDL_MouseButtonEvent)', int(c_sizeof(bt), int32), 40_int32)
   call expect(ok, 'sizeof(SDL_MouseWheelEvent)', int(c_sizeof(wh), int32), 56_int32)
   call expect(ok, 'SDL_CommonEvent.timestamp', off(c_loc(e%timestamp), c_loc(e)), 8_int32)
   call expect(ok, 'SDL_WindowEvent.windowID', off(c_loc(w%window_id), c_loc(w)), 16_int32)
   call expect(ok, 'SDL_WindowEvent.data1', off(c_loc(w%data1), c_loc(w)), 20_int32)
   call expect(ok, 'SDL_WindowEvent.data2', off(c_loc(w%data2), c_loc(w)), 24_int32)
   call expect(ok, 'SDL_KeyboardEvent.windowID', off(c_loc(k%window_id), c_loc(k)), 16_int32)
   call expect(ok, 'SDL_KeyboardEvent.which', off(c_loc(k%which), c_loc(k)), 20_int32)
   call expect(ok, 'SDL_KeyboardEvent.scancode', off(c_loc(k%scancode), c_loc(k)), 24_int32)
   call expect(ok, 'SDL_KeyboardEvent.key', off(c_loc(k%key), c_loc(k)), 28_int32)
   call expect(ok, 'SDL_KeyboardEvent.mod', off(c_loc(k%mod), c_loc(k)), 32_int32)
   call expect(ok, 'SDL_KeyboardEvent.raw', off(c_loc(k%raw), c_loc(k)), 34_int32)
   call expect(ok, 'SDL_KeyboardEvent.down', off(c_loc(k%down), c_loc(k)), 36_int32)
   call expect(ok, 'SDL_KeyboardEvent.repeat', off(c_loc(k%repeat), c_loc(k)), 37_int32)
   call expect(ok, 'SDL_TextInputEvent.windowID', off(c_loc(t%window_id), c_loc(t)), 16_int32)
   call expect(ok, 'SDL_TextInputEvent.text', off(c_loc(t%text), c_loc(t)), 24_int32)
   call expect(ok, 'SDL_MouseMotionEvent.windowID', off(c_loc(m%window_id), c_loc(m)), 16_int32)
   call expect(ok, 'SDL_MouseMotionEvent.which', off(c_loc(m%which), c_loc(m)), 20_int32)
   call expect(ok, 'SDL_MouseMotionEvent.state', off(c_loc(m%state), c_loc(m)), 24_int32)
   call expect(ok, 'SDL_MouseMotionEvent.x', off(c_loc(m%x), c_loc(m)), 28_int32)
   call expect(ok, 'SDL_MouseMotionEvent.y', off(c_loc(m%y), c_loc(m)), 32_int32)
   call expect(ok, 'SDL_MouseMotionEvent.xrel', off(c_loc(m%xrel), c_loc(m)), 36_int32)
   call expect(ok, 'SDL_MouseMotionEvent.yrel', off(c_loc(m%yrel), c_loc(m)), 40_int32)
   call expect(ok, 'SDL_MouseButtonEvent.windowID', off(c_loc(bt%window_id), c_loc(bt)), 16_int32)
   call expect(ok, 'SDL_MouseButtonEvent.which', off(c_loc(bt%which), c_loc(bt)), 20_int32)
   call expect(ok, 'SDL_MouseButtonEvent.button', off(c_loc(bt%button), c_loc(bt)), 24_int32)
   call expect(ok, 'SDL_MouseButtonEvent.down', off(c_loc(bt%down), c_loc(bt)), 25_int32)
   call expect(ok, 'SDL_MouseButtonEvent.clicks', off(c_loc(bt%clicks), c_loc(bt)), 26_int32)
   call expect(ok, 'SDL_MouseButtonEvent.x', off(c_loc(bt%x), c_loc(bt)), 28_int32)
   call expect(ok, 'SDL_MouseButtonEvent.y', off(c_loc(bt%y), c_loc(bt)), 32_int32)
   call expect(ok, 'SDL_MouseWheelEvent.windowID', off(c_loc(wh%window_id), c_loc(wh)), 16_int32)
   call expect(ok, 'SDL_MouseWheelEvent.which', off(c_loc(wh%which), c_loc(wh)), 20_int32)
   call expect(ok, 'SDL_MouseWheelEvent.x', off(c_loc(wh%x), c_loc(wh)), 24_int32)
   call expect(ok, 'SDL_MouseWheelEvent.y', off(c_loc(wh%y), c_loc(wh)), 28_int32)
   call expect(ok, 'SDL_MouseWheelEvent.direction', off(c_loc(wh%direction), c_loc(wh)), 32_int32)
   call expect(ok, 'SDL_MouseWheelEvent.mouse_x', off(c_loc(wh%mouse_x), c_loc(wh)), 36_int32)
   call expect(ok, 'SDL_MouseWheelEvent.mouse_y', off(c_loc(wh%mouse_y), c_loc(wh)), 40_int32)
   call expect(ok, 'SDL_MouseWheelEvent.integer_x', off(c_loc(wh%integer_x), c_loc(wh)), 44_int32)
   call expect(ok, 'SDL_MouseWheelEvent.integer_y', off(c_loc(wh%integer_y), c_loc(wh)), 48_int32)
   endfunction check_layout

   subroutine expect(ok, name, got, want)
   !< A size or an offset checked.
   logical,          intent(inout) :: ok   !< All equal so far.
   character(len=*), intent(in)    :: name !< What.
   integer(int32),   intent(in)    :: got  !< The Fortran type's.
   integer(int32),   intent(in)    :: want !< SDL's.

   if (got == want) return
   ok = .false.
   write(output_unit, '(A,A,A,I0,A,I0)') 'figure_test_ui_sdl3: ', name, ' is ', got, ', SDL''s ', want
   endsubroutine expect

   function off(member, whole) result(o)
   !< A member's byte offset in its structure.
   type(c_ptr), intent(in) :: member !< The member's address.
   type(c_ptr), intent(in) :: whole  !< The structure's.
   integer(int32)          :: o      !< Offset.

   o = int(transfer(member, 0_c_intptr_t) - transfer(whole, 0_c_intptr_t), int32)
   endfunction off

   function check_mapping() result(nbad_)
   !< `sdl3_key_to_imgui` against `ImGui_ImplSDL3_KeyEventToImGuiKey`: every scancode with every keycode of 0 to 511
   !< and of the extended range; the table's entries all mapped.
   integer(int32) :: nbad_ !< Mappings differing.
   integer(int32) :: s, kc, k, ka, kb !< Scancode, keycode, its index, the two keys.

   nbad_ = 0_int32
   do s = 0_int32, 511_int32
      do k = 0_int32, 1023_int32
         kc = k
         if (k >= 512_int32) kc = X + (k - 512_int32)
         ka = int(ImGui_ImplSDL3_KeyEventToImGuiKey(int(kc, c_int32_t), int(s, c_int)), int32)
         kb = sdl3_key_to_imgui(kc, s)
         if (ka == kb) cycle
         nbad_ = nbad_ + 1_int32
         if (nbad_ <= 10_int32) write(output_unit, '(A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_sdl3: keycode ', kc, &
                                                                           ' scancode ', s, ': Dear ImGui ', ka, ', B ', kb
      enddo
   enddo
   do k = 1_int32, NK
      if (sdl3_key_to_imgui(TABLE(1, k), TABLE(2, k)) == int(ImGuiKey_None, int32)) nbad_ = nbad_ + 1_int32
   enddo
   endfunction check_mapping

   function check_init() result(ok)
   !< The backends' states after init: the window, its ID, the global mouse state and the capture (none offscreen),
   !< the cursors created (none offscreen).
   logical        :: ok !< All equal.
   integer(int32) :: k  !< Cursor.

   ok = bd_i64(B_WINDOW) == transfer(window, 0_int64) .and. bd_i32(B_WINDOW_ID) == window_id .and. &
        bd%window_id == window_id
   ok = ok .and. transfer(vpraw(V_HANDLE + 1:V_HANDLE + 8), 0_int64) == int(window_id, int64) ! single viewport: the
                                                                                            ! events' window test
   ok = ok .and. ((bdraw(B_GLOBAL + 1) /= 0_c_int8_t) .eqv. bd%mouse_can_use_global_state)
   ok = ok .and. bd_i32(B_CAPTURE) == bd%mouse_capture_mode
   do k = 0_int32, int(ImGuiMouseCursor_COUNT, int32) - 1_int32
      ok = ok .and. ((bd_i64(B_CURSORS + 8_int32 * k) /= 0_int64) .eqv. bd%cursor_created(k))
   enddo
   ok = ok .and. bd%frequency == int(SDL_GetPerformanceFrequency(), int64)
   if (.not. ok) write(output_unit, '(A)') 'figure_test_ui_sdl3: the backends differ after init'
   endfunction check_init

   function check_alone() result(ok)
   !< B's paths the offscreen driver cannot reach, against the backend's code: the drivers' global mouse state and
   !< capture, the global mouse position when focused but not hovered (and not otherwise), the capture after a drag,
   !< the minimized size, the cursor's shape set only when it changes (the arrow for a missing one).
   logical                :: ok    !< All as the backend's code gives.
   type(sdl3_backend)     :: s     !< A backend.
   type(io_state)         :: io    !< Its IO.
   type(sdl3_frame_input) :: fr    !< A window's state.
   real(c_float)          :: ds(2), fs(2), d !< Display size, scale, time step.
   integer(int32)         :: hide, set_cur  !< Cursor decision.

   ok = .true.
   call sdl3_init(s, 7_int32, 1000_int64, 'x11')
   ok = ok .and. s%mouse_can_use_global_state .and. s%mouse_capture_mode == SDL3_CAPTURE_ENABLED_AFTER_DRAG
   call sdl3_init(s, 7_int32, 1000_int64, 'windows')
   ok = ok .and. s%mouse_can_use_global_state .and. s%mouse_capture_mode == SDL3_CAPTURE_ENABLED
   call sdl3_init(s, 7_int32, 1000_int64, 'wayland')
   ok = ok .and. .not. s%mouse_can_use_global_state .and. s%mouse_capture_mode == SDL3_CAPTURE_DISABLED
   call sdl3_init(s, 7_int32, 1000_int64, 'cocoa')
   ok = ok .and. s%mouse_capture_mode == SDL3_CAPTURE_ENABLED
   ! focused, not hovered: the global position less the window's, floored by the IO
   fr%window_size = [100_int32, 50_int32]
   fr%pixel_size = [200_int32, 75_int32]
   fr%counter = 5000_int64
   fr%app_focused = .true.
   fr%mouse_hovered = .false.
   fr%global_mouse = [130.75_c_float, 90.5_c_float]
   fr%window_pos = [100_int32, 60_int32]
   call sdl3_new_frame(s, io, fr, 1_int32, ds, fs, d)
   ok = ok .and. io%n_events == 1_int32 .and. io%ev_x(1) == 30.0_c_float .and. io%ev_y(1) == 30.0_c_float
   ok = ok .and. ds(1) == 100.0_c_float .and. fs(1) == 2.0_c_float .and. fs(2) == 1.5_c_float
   ok = ok .and. d == 1.0_c_float / 60.0_c_float .and. s%capture_mouse == 0_int32
   ! hovered, or a button down, or relative mode, or not focused: no global position
   fr%counter = 5250_int64
   fr%mouse_hovered = .true.
   call sdl3_new_frame(s, io, fr, 2_int32, ds, fs, d)
   ok = ok .and. io%n_events == 1_int32 .and. d == real(250.0_real64 / 1000.0_real64, c_float)
   fr%mouse_hovered = .false.
   fr%relative_mouse_mode = .true.
   call sdl3_new_frame(s, io, fr, 3_int32, ds, fs, d)
   ok = ok .and. io%n_events == 1_int32 .and. d == real(1.0_real64 / 1000.0_real64, c_float) ! the counter stalled
   fr%relative_mouse_mode = .false.
   fr%app_focused = .false.
   call sdl3_new_frame(s, io, fr, 4_int32, ds, fs, d)
   ok = ok .and. io%n_events == 1_int32
   ! the capture: while a button is down (enabled), once it drags 1 pixel (after a drag)
   s%mouse_buttons_down = 1_int32
   fr%app_focused = .true.
   call sdl3_new_frame(s, io, fr, 5_int32, ds, fs, d)
   ok = ok .and. s%capture_mouse == 1_int32 .and. io%n_events == 1_int32
   s%mouse_capture_mode = SDL3_CAPTURE_ENABLED_AFTER_DRAG
   io%mouse_down(1) = .true.
   io%mouse_drag_max_distance_sqr(1) = 0.5_c_float
   call sdl3_new_frame(s, io, fr, 6_int32, ds, fs, d)
   ok = ok .and. s%capture_mouse == 0_int32
   io%mouse_drag_max_distance_sqr(1) = 1.0_c_float
   call sdl3_new_frame(s, io, fr, 7_int32, ds, fs, d)
   ok = ok .and. s%capture_mouse == 1_int32
   ! minimized: no display, the scale 1
   fr%minimized = .true.
   call sdl3_new_frame(s, io, fr, 8_int32, ds, fs, d)
   ok = ok .and. all(ds == 0.0_c_float) .and. all(fs == 1.0_c_float)
   ! the cursors: a missing one falls back to the arrow, set once
   s%cursor_created = .false.
   s%cursor_created(ImGuiMouseCursor_Arrow) = .true.
   call sdl3_mouse_cursor(s, int(ImGuiMouseCursor_Hand, int32), .false., .false., hide, set_cur)
   ok = ok .and. hide == 0_int32 .and. set_cur == ImGuiMouseCursor_Arrow
   call sdl3_mouse_cursor(s, int(ImGuiMouseCursor_Arrow, int32), .false., .false., hide, set_cur)
   ok = ok .and. hide == 0_int32 .and. set_cur == -1_int32
   s%cursor_created(ImGuiMouseCursor_Hand) = .true.
   call sdl3_mouse_cursor(s, int(ImGuiMouseCursor_Hand, int32), .false., .false., hide, set_cur)
   ok = ok .and. hide == 0_int32 .and. set_cur == ImGuiMouseCursor_Hand
   call sdl3_mouse_cursor(s, int(ImGuiMouseCursor_None, int32), .false., .false., hide, set_cur)
   ok = ok .and. hide == 1_int32 .and. set_cur == -1_int32
   call sdl3_mouse_cursor(s, int(ImGuiMouseCursor_Hand, int32), .false., .true., hide, set_cur)
   ok = ok .and. hide == -1_int32 .and. set_cur == -1_int32
   if (.not. ok) write(output_unit, '(A)') 'figure_test_ui_sdl3: B alone differs from the backend''s code'
   endfunction check_alone

   ! the states

   subroutine names()
   !< Each compared IO value's name.
   integer(int32) :: k, j !< Counters.

   vname(1) = 'time'
   vname(2:3) = ['MousePos.x', 'MousePos.y']
   vname(4:5) = ['MouseDelta.x', 'MouseDelta.y']
   vname(6:8) = [character(len=32) :: 'MouseWheel', 'MouseWheelH', 'MouseSource']
   do j = 0_int32, NB - 1_int32
      write(vname(9 + j), '(A,I0,A)') 'MouseDown[', j, ']'
      write(vname(14 + j), '(A,I0,A)') 'MouseClicked[', j, ']'
      write(vname(19 + j), '(A,I0,A)') 'MouseReleased[', j, ']'
      write(vname(24 + j), '(A,I0,A)') 'MouseDoubleClicked[', j, ']'
      write(vname(29 + j), '(A,I0,A)') 'MouseClickedCount[', j, ']'
      write(vname(34 + j), '(A,I0,A)') 'MouseClickedLastCount[', j, ']'
      write(vname(39 + j), '(A,I0,A)') 'MouseClickedTime[', j, ']'
      write(vname(44 + j), '(A,I0,A)') 'MouseReleasedTime[', j, ']'
      write(vname(49 + 2 * j), '(A,I0,A)') 'MouseClickedPos[', j, '].x'
      write(vname(50 + 2 * j), '(A,I0,A)') 'MouseClickedPos[', j, '].y'
      write(vname(59 + j), '(A,I0,A)') 'MouseDownDuration[', j, ']'
      write(vname(64 + j), '(A,I0,A)') 'MouseDownDurationPrev[', j, ']'
      write(vname(69 + 2 * j), '(A,I0,A)') 'MouseDragMaxDistanceAbs[', j, '].x'
      write(vname(70 + 2 * j), '(A,I0,A)') 'MouseDragMaxDistanceAbs[', j, '].y'
      write(vname(79 + j), '(A,I0,A)') 'MouseDragMaxDistanceSqr[', j, ']'
   enddo
   vname(84:90) = [character(len=32) :: 'KeyCtrl', 'KeyShift', 'KeyAlt', 'KeySuper', 'KeyMods', 'AppFocusLost', &
                   'InputQueueCharacters.Size']
   do j = 1_int32, NCHARS
      write(vname(90 + j), '(A,I0,A)') 'InputQueueCharacters[', j - 1_int32, ']'
   enddo
   do k = 0_int32, IO_KEYS - 1_int32
      j = 90_int32 + NCHARS + 4_int32 * k
      write(vname(j + 1), '(A,I0,A)') 'KeysData[', k, '].Down'
      write(vname(j + 2), '(A,I0,A)') 'KeysData[', k, '].DownDuration'
      write(vname(j + 3), '(A,I0,A)') 'KeysData[', k, '].DownDurationPrev'
      write(vname(j + 4), '(A,I0,A)') 'KeysData[', k, '].AnalogValue'
   enddo
   endsubroutine names

   subroutine snapshot_imgui(v)
   !< Dear ImGui's IO values, from its bytes.
   real(real64), intent(out)       :: v(NV)   !< Values.
   integer(c_int16_t), pointer     :: wc(:)   !< The characters.
   type(c_ptr)                     :: p       !< Their data.
   integer(int32)                  :: j, k, n !< Counters, characters.

   v = 0.0_real64
   v(1) = igGetTime()
   v(2) = rd_f32(O_MOUSE_POS)
   v(3) = rd_f32(O_MOUSE_POS + 4_int32)
   v(4) = rd_f32(O_MOUSE_DELTA)
   v(5) = rd_f32(O_MOUSE_DELTA + 4_int32)
   v(6) = rd_f32(O_WHEEL)
   v(7) = rd_f32(O_WHEEL_H)
   v(8) = rd_i32(O_SOURCE)
   do j = 0_int32, NB - 1_int32
      v(9 + j) = b2r(rd_bool(O_MOUSE_DOWN + j))
      v(14 + j) = b2r(rd_bool(O_CLICKED + j))
      v(19 + j) = b2r(rd_bool(O_RELEASED + j))
      v(24 + j) = b2r(rd_bool(O_DBL_CLICKED + j))
      v(29 + j) = rd_u16(O_COUNT + 2_int32 * j)
      v(34 + j) = rd_u16(O_LAST_COUNT + 2_int32 * j)
      v(39 + j) = rd_f64(O_CLICKED_TIME + 8_int32 * j)
      v(44 + j) = rd_f64(O_RELEASED_TIME + 8_int32 * j)
      v(49 + 2 * j) = rd_f32(O_CLICKED_POS + 8_int32 * j)
      v(50 + 2 * j) = rd_f32(O_CLICKED_POS + 8_int32 * j + 4_int32)
      v(59 + j) = rd_f32(O_DURATION + 4_int32 * j)
      v(64 + j) = rd_f32(O_DURATION_PREV + 4_int32 * j)
      v(69 + 2 * j) = rd_f32(O_DRAG_ABS + 8_int32 * j)
      v(70 + 2 * j) = rd_f32(O_DRAG_ABS + 8_int32 * j + 4_int32)
      v(79 + j) = rd_f32(O_DRAG_SQR + 4_int32 * j)
   enddo
   do j = 0_int32, 3_int32
      v(84 + j) = b2r(rd_bool(O_KEY_CTRL + j))
   enddo
   v(88) = rd_i32(O_KEY_MODS)
   v(89) = b2r(rd_bool(O_FOCUS_LOST))
   n = rd_i32(O_CHARS)
   v(90) = n
   if (n > 0_int32) then
      p = transfer(raw(O_CHARS + 9:O_CHARS + 16), p)
      call c_f_pointer(p, wc, [n])
      do j = 1_int32, min(n, NCHARS)
         v(90 + j) = iand(int(wc(j), int32), 65535_int32)
      enddo
   endif
   do k = 0_int32, IO_KEYS - 1_int32
      j = 90_int32 + NCHARS + 4_int32 * k
      v(j + 1) = b2r(rd_bool(O_KEYS + 16_int32 * k))
      v(j + 2) = rd_f32(O_KEYS + 16_int32 * k + 4_int32)
      v(j + 3) = rd_f32(O_KEYS + 16_int32 * k + 8_int32)
      v(j + 4) = rd_f32(O_KEYS + 16_int32 * k + 12_int32)
   enddo
   endsubroutine snapshot_imgui

   subroutine snapshot_b(io, v)
   !< B's IO values.
   type(io_state), intent(in)  :: io    !< B's IO.
   real(real64),   intent(out) :: v(NV) !< Values.
   integer(int32)              :: j, k  !< Counters.

   v = 0.0_real64
   v(1) = io%time
   v(2) = io%mouse_pos(1)
   v(3) = io%mouse_pos(2)
   v(4) = io%mouse_delta(1)
   v(5) = io%mouse_delta(2)
   v(6) = io%mouse_wheel
   v(7) = io%mouse_wheel_h
   v(8) = io%mouse_source
   do j = 0_int32, NB - 1_int32
      v(9 + j) = b2r(io%mouse_down(j))
      v(14 + j) = b2r(io%mouse_clicked(j))
      v(19 + j) = b2r(io%mouse_released(j))
      v(24 + j) = b2r(io%mouse_double_clicked(j))
      v(29 + j) = io%mouse_clicked_count(j)
      v(34 + j) = io%mouse_clicked_last_count(j)
      v(39 + j) = io%mouse_clicked_time(j)
      v(44 + j) = io%mouse_released_time(j)
      v(49 + 2 * j) = io%mouse_clicked_pos(1, j)
      v(50 + 2 * j) = io%mouse_clicked_pos(2, j)
      v(59 + j) = io%mouse_down_duration(j)
      v(64 + j) = io%mouse_down_duration_prev(j)
      v(69 + 2 * j) = io%mouse_drag_max_distance_abs(1, j)
      v(70 + 2 * j) = io%mouse_drag_max_distance_abs(2, j)
      v(79 + j) = io%mouse_drag_max_distance_sqr(j)
   enddo
   v(84) = b2r(io%key_ctrl)
   v(85) = b2r(io%key_shift)
   v(86) = b2r(io%key_alt)
   v(87) = b2r(io%key_super)
   v(88) = io%key_mods
   v(89) = b2r(io%app_focus_lost)
   v(90) = io%n_chars
   do j = 1_int32, min(io%n_chars, NCHARS)
      v(90 + j) = io%chars(j)
   enddo
   do k = 0_int32, IO_KEYS - 1_int32
      j = 90_int32 + NCHARS + 4_int32 * k
      v(j + 1) = b2r(io%key_down(k))
      v(j + 2) = io%key_down_duration(k)
      v(j + 3) = io%key_down_duration_prev(k)
      v(j + 4) = io%key_analog(k)
   enddo
   endsubroutine snapshot_b

   ! bytes

   pure function l2i(l) result(i)
   !< A logical as 1 or 0.
   logical, intent(in) :: l !< Logical.
   integer(int32)      :: i !< 1 or 0.

   i = merge(1_int32, 0_int32, l)
   endfunction l2i

   pure function b2r(l) result(r)
   !< A logical as 1 or 0.
   logical, intent(in) :: l !< Logical.
   real(real64)        :: r !< 1 or 0.

   r = merge(1.0_real64, 0.0_real64, l)
   endfunction b2r

   function rd_f32(o) result(r)
   !< A `float` of the IO at a byte offset.
   integer(int32), intent(in) :: o !< Offset.
   real(c_float)              :: r !< Value.

   r = transfer(raw(o + 1:o + 4), r)
   endfunction rd_f32

   function rd_f64(o) result(r)
   !< A `double` of the IO at a byte offset.
   integer(int32), intent(in) :: o !< Offset.
   real(c_double)             :: r !< Value.

   r = transfer(raw(o + 1:o + 8), r)
   endfunction rd_f64

   function rd_i32(o) result(r)
   !< An `int` of the IO at a byte offset.
   integer(int32), intent(in) :: o !< Offset.
   integer(int32)             :: r !< Value.

   r = transfer(raw(o + 1:o + 4), r)
   endfunction rd_i32

   subroutine wr_i32(o, v)
   !< An `int` of the IO written at a byte offset.
   integer(int32), intent(in) :: o !< Offset.
   integer(int32), intent(in) :: v !< Value.

   raw(o + 1:o + 4) = transfer(v, raw(1:4))
   endsubroutine wr_i32

   function rd_u16(o) result(r)
   !< An `ImU16` of the IO at a byte offset.
   integer(int32), intent(in) :: o !< Offset.
   real(real64)               :: r !< Value.
   integer(c_int16_t)         :: h !< Bits.

   h = transfer(raw(o + 1:o + 2), h)
   r = real(iand(int(h, int32), 65535_int32), real64)
   endfunction rd_u16

   function rd_bool(o) result(r)
   !< A `bool` of the IO at a byte offset.
   integer(int32), intent(in) :: o !< Offset.
   logical                    :: r !< Value.

   r = raw(o + 1) /= 0_c_int8_t
   endfunction rd_bool

   function bd_i32(o) result(r)
   !< A 32-bit integer of the backend's data at a byte offset.
   integer(int32), intent(in) :: o !< Offset.
   integer(int32)             :: r !< Value.

   r = transfer(bdraw(o + 1:o + 4), r)
   endfunction bd_i32

   function bd_i64(o) result(r)
   !< A 64-bit integer (or pointer) of the backend's data at a byte offset.
   integer(int32), intent(in) :: o !< Offset.
   integer(int64)             :: r !< Value.

   r = transfer(bdraw(o + 1:o + 8), r)
   endfunction bd_i64

   subroutine bd_set_i64(o, v)
   !< A 64-bit integer of the backend's data written at a byte offset.
   integer(int32), intent(in) :: o !< Offset.
   integer(int64), intent(in) :: v !< Value.

   bdraw(o + 1:o + 8) = transfer(v, bdraw(1:8))
   endsubroutine bd_set_i64
endprogram figure_test_ui_sdl3
