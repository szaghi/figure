!< figure_remote, the remote mode's seam: which server serves the browser (the Fortran path: figure_remote_server).
module figure_remote
!< figure_remote, the remote mode's seam: which server serves the browser (the Fortran path: figure_remote_server).
!<
!< szaghi/figure#15 P25, §2: one module name, two implementations, a build mode's `src` picking one (no run-time flag).
!< This one, `src/paths/fortran/remote/`, is the Fortran path's: `remote_install` gives the native layer the hooks of
!< the server written in Fortran (fig_set_remote_hooks), so that the native frame loop's calls of figure_remote
!< (start, serve, send_frame, the textures, the clipboard, wake, stop, ...) reach figure_remote_server in place of
!< native/figure_remote.cpp's server. The hooks are the bind(C) procedures below: each converts C's arguments and
!< calls the server. The current path's implementation (`src/paths/imgui/remote/`) installs nothing.
!<
!< The Fortran path's own loop (figure_hub_remote_loop, szaghi/figure#15 G3 H6) calls figure_remote_server directly
!< and installs nothing: `app%init_remote` no longer calls `remote_install`. Its caller is the side-by-side tests'
!< reference (src/tests/fortran/figure_hub_loop_ref.F90's `ref_app_init_remote`, the C++ loop), after
!< `remote_select(fortran=.false.)`, which makes the next `remote_install` remove the hooks and leave
!< native/figure_remote.cpp's server in place: figure_test_remote_wire runs one scripted session on each loop and
!< server in the same program and compares what they send, to the byte.
use, intrinsic :: iso_c_binding, only : c_associated, c_char, c_f_pointer, c_float, c_funloc, c_funptr, c_int, &
                                        c_loc, c_long_long, c_null_char, c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int32, int64
use figure_remote_server, only : remote_clipboard, remote_frame_pending, remote_new_texture_id, remote_open_url, &
                                 remote_queue_busy, remote_send_frame, remote_serve, remote_set_background, &
                                 remote_set_clipboard, remote_set_compression, remote_set_lossy, remote_set_token, &
                                 remote_start, remote_stop, remote_take_wake_reasons, remote_texture_destroy, &
                                 remote_texture_pixels, remote_texture_update, remote_token, remote_wake

implicit none
private
public :: remote_install, remote_select

type, bind(C) :: remote_hooks_t
   !< fig_remote_hooks_t (native/figure_native.h), member for member.
   type(c_funptr) :: start             !< start.
   type(c_funptr) :: stop              !< stop.
   type(c_funptr) :: serve             !< serve.
   type(c_funptr) :: wake              !< wake.
   type(c_funptr) :: take_wake_reasons !< take_wake_reasons.
   type(c_funptr) :: frame_pending     !< frame_pending.
   type(c_funptr) :: queue_busy        !< queue_busy.
   type(c_funptr) :: send_frame        !< send_frame.
   type(c_funptr) :: texture_update    !< texture_update.
   type(c_funptr) :: texture_destroy   !< texture_destroy.
   type(c_funptr) :: texture_pixels    !< texture_pixels.
   type(c_funptr) :: set_background    !< set_background.
   type(c_funptr) :: set_compression   !< set_compression.
   type(c_funptr) :: set_lossy         !< set_lossy.
   type(c_funptr) :: set_token         !< set_token.
   type(c_funptr) :: token             !< token.
   type(c_funptr) :: set_clipboard     !< set_clipboard.
   type(c_funptr) :: clipboard         !< clipboard.
   type(c_funptr) :: open_url          !< open_url.
   type(c_funptr) :: new_texture_id    !< new_texture_id.
endtype remote_hooks_t

logical, save :: use_fortran = .true. !< The next install hooks the Fortran server.

interface
   function fig_set_remote_hooks(hooks) result(status) bind(C, name='fig_set_remote_hooks')
   !< The remote server's hooks (null: native/figure_remote.cpp's server).
   import :: c_int, c_ptr
   type(c_ptr), value :: hooks  !< `const fig_remote_hooks_t*`, or null.
   integer(c_int)     :: status !< FIG_OK.
   endfunction fig_set_remote_hooks
endinterface

contains
   subroutine remote_install()
   !< Install the path's remote server in the native layer, before the app's contexts are made: the Fortran server's
   !< hooks (or none, after `remote_select(fortran=.false.)`).
   type(remote_hooks_t), target, save :: hooks !< The hooks (the native layer copies them).
   integer(c_int)                     :: s     !< Status (always FIG_OK).

   if (.not. use_fortran) then
      s = fig_set_remote_hooks(c_null_ptr)
      return
   endif
   hooks = remote_hooks_t(start=c_funloc(h_start), stop=c_funloc(h_stop), serve=c_funloc(h_serve), &
                          wake=c_funloc(h_wake), take_wake_reasons=c_funloc(h_take_wake_reasons), &
                          frame_pending=c_funloc(h_frame_pending), queue_busy=c_funloc(h_queue_busy), &
                          send_frame=c_funloc(h_send_frame), texture_update=c_funloc(h_texture_update), &
                          texture_destroy=c_funloc(h_texture_destroy), texture_pixels=c_funloc(h_texture_pixels), &
                          set_background=c_funloc(h_set_background), set_compression=c_funloc(h_set_compression), &
                          set_lossy=c_funloc(h_set_lossy), set_token=c_funloc(h_set_token), token=c_funloc(h_token), &
                          set_clipboard=c_funloc(h_set_clipboard), clipboard=c_funloc(h_clipboard), &
                          open_url=c_funloc(h_open_url), new_texture_id=c_funloc(h_new_texture_id))
   s = fig_set_remote_hooks(c_loc(hooks))
   endsubroutine remote_install

   subroutine remote_select(fortran)
   !< Which server the next `remote_install` hooks: the Fortran one (default), or native/figure_remote.cpp's (false).
   logical, intent(in) :: fortran !< The Fortran server.

   use_fortran = fortran
   endsubroutine remote_select

   function c_string(p, n) result(text)
   !< C's text (pointer, length; a negative length: NUL-terminated; null: empty) as Fortran's.
   type(c_ptr),    intent(in)              :: p    !< Text.
   integer(c_int), intent(in)              :: n    !< Its length (-1: up to its NUL).
   character(len=:), allocatable           :: text !< Text.
   character(kind=c_char), pointer         :: c(:) !< Its characters.
   integer(int64)                          :: m, k !< Length, counter.

   text = ''
   if (.not. c_associated(p)) return
   if (n >= 0_c_int) then
      m = int(n, int64)
   else
      call c_f_pointer(p, c, [huge(0_int32)])
      m = 0_int64
      do while (c(m + 1_int64) /= c_null_char)
         m = m + 1_int64
      enddo
   endif
   if (m <= 0_int64) return
   call c_f_pointer(p, c, [m])
   deallocate(text)
   allocate(character(len=m) :: text)
   do k = 1_int64, m
      text(k:k) = c(k)
   enddo
   endfunction c_string

   ! the hooks (fig_remote_hooks_t's members)

   function h_start(host, host_len, port, bound_port, err, err_len) result(ok) bind(C)
   !< start: listen on host:port.
   type(c_ptr),    value       :: host       !< Host.
   integer(c_int), value       :: host_len   !< Its length.
   integer(c_int), value       :: port       !< Port.
   integer(c_int), intent(out) :: bound_port !< Port bound.
   type(c_ptr),    intent(out) :: err        !< Why not (valid until the next start).
   integer(c_int), intent(out) :: err_len    !< Its length.
   integer(c_int)              :: ok         !< 1 listening.
   character(len=:), allocatable, target, save :: why !< Why not.

   ok = 0_c_int
   if (remote_start(c_string(host, host_len), port, bound_port, why)) ok = 1_c_int
   why = why//' '
   err = c_loc(why)
   err_len = int(len(why) - 1, c_int)
   endfunction h_start

   subroutine h_stop() bind(C)
   !< stop.
   call remote_stop()
   endsubroutine h_stop

   function h_serve(timeout_ms) result(got) bind(C)
   !< serve.
   integer(c_int), value :: timeout_ms !< Time-out [ms].
   integer(c_int)        :: got        !< 1 redraw.

   got = 0_c_int
   if (remote_serve(int(timeout_ms, int32))) got = 1_c_int
   endfunction h_serve

   subroutine h_wake() bind(C)
   !< wake (from any thread).
   call remote_wake()
   endsubroutine h_wake

   function h_take_wake_reasons(n) result(p) bind(C)
   !< take_wake_reasons.
   integer(c_int), intent(out) :: n !< Length.
   type(c_ptr)                 :: p !< Text.

   call remote_take_wake_reasons(p, n)
   endfunction h_take_wake_reasons

   function h_frame_pending() result(yes) bind(C)
   !< frame_pending.
   integer(c_int) :: yes !< 1 pending.

   yes = 0_c_int
   if (remote_frame_pending()) yes = 1_c_int
   endfunction h_frame_pending

   function h_queue_busy() result(yes) bind(C)
   !< queue_busy.
   integer(c_int) :: yes !< 1 busy.

   yes = 0_c_int
   if (remote_queue_busy()) yes = 1_c_int
   endfunction h_queue_busy

   subroutine h_send_frame(draw_data) bind(C)
   !< send_frame (the draw data are read again from Dear ImGui: figure_render_imgui).
   type(c_ptr), value :: draw_data !< ImDrawData (not used).

   associate(d => draw_data)
   endassociate
   call remote_send_frame()
   endsubroutine h_send_frame

   subroutine h_texture_update(id, width, height, rgba, linear) bind(C)
   !< texture_update.
   integer(c_long_long), value :: id     !< Id.
   integer(c_int),       value :: width  !< Width [pixels].
   integer(c_int),       value :: height !< Height [pixels].
   type(c_ptr),          value :: rgba   !< RGBA pixels.
   integer(c_int),       value :: linear !< 1 linear filtering.

   call remote_texture_update(int(id, int64), int(width, int32), int(height, int32), rgba, linear /= 0_c_int)
   endsubroutine h_texture_update

   subroutine h_texture_destroy(id) bind(C)
   !< texture_destroy.
   integer(c_long_long), value :: id !< Id.

   call remote_texture_destroy(int(id, int64))
   endsubroutine h_texture_destroy

   function h_texture_pixels(id, width, height, rgba, linear) result(found) bind(C)
   !< texture_pixels.
   integer(c_long_long), value       :: id     !< Id.
   integer(c_int),       intent(out) :: width  !< Width [pixels].
   integer(c_int),       intent(out) :: height !< Height [pixels].
   type(c_ptr),          intent(out) :: rgba   !< RGBA pixels.
   integer(c_int),       intent(out) :: linear !< 1 linear filtering.
   integer(c_int)                    :: found  !< 1 kept.

   found = 0_c_int
   if (remote_texture_pixels(int(id, int64), width, height, rgba, linear)) found = 1_c_int
   endfunction h_texture_pixels

   subroutine h_set_background(r, g, b) bind(C)
   !< set_background.
   real(c_float), value :: r, g, b !< Colour.

   call remote_set_background(r, g, b)
   endsubroutine h_set_background

   subroutine h_set_compression(mode) bind(C)
   !< set_compression.
   integer(c_int), value :: mode !< 0 auto, 1 always, 2 never.

   call remote_set_compression(int(mode, int32))
   endsubroutine h_set_compression

   subroutine h_set_lossy(on) bind(C)
   !< set_lossy.
   integer(c_int), value :: on !< 1 on.

   call remote_set_lossy(on /= 0_c_int)
   endsubroutine h_set_lossy

   subroutine h_set_token(text, n) bind(C)
   !< set_token.
   type(c_ptr),    value :: text !< Token.
   integer(c_int), value :: n    !< Its length.

   call remote_set_token(c_string(text, n))
   endsubroutine h_set_token

   function h_token(n) result(p) bind(C)
   !< token.
   integer(c_int), intent(out) :: n !< Length.
   type(c_ptr)                 :: p !< Text.

   call remote_token(p, n)
   endfunction h_token

   subroutine h_set_clipboard(text) bind(C)
   !< set_clipboard.
   type(c_ptr), value :: text !< NUL-terminated text, or null.

   call remote_set_clipboard(c_string(text, -1_c_int))
   endsubroutine h_set_clipboard

   function h_clipboard() result(p) bind(C)
   !< clipboard.
   type(c_ptr) :: p !< NUL-terminated text.

   p = remote_clipboard()
   endfunction h_clipboard

   subroutine h_open_url(url) bind(C)
   !< open_url.
   type(c_ptr), value :: url !< NUL-terminated URL, or null.

   call remote_open_url(c_string(url, -1_c_int))
   endsubroutine h_open_url

   function h_new_texture_id() result(id) bind(C)
   !< new_texture_id.
   integer(c_long_long) :: id !< Id.

   id = int(remote_new_texture_id(), c_long_long)
   endfunction h_new_texture_id
endmodule figure_remote
