!< figure_view3d_native, the 3-D view's seam (implementation in Fortran: figure_view3d_raster, figure_core).
module figure_view3d_native
!< figure_view3d_native, the 3-D view's seam (implementation in Fortran: figure_view3d_raster, figure_core).
!<
!< szaghi/figure#15 G3 (step 05). What `view3d_object` (src/lib/figure_view3d.F90) and the gizmos (figure_gizmo) call,
!< under the names, arguments, statuses and messages of the Dear ImGui build's module (v0.9.0's src/paths/imgui/view3d/: the native
!< layer's `fig_view3d_*`, native/figure_view3d.cpp): the registry of views (integer handles from 1, never reused), the
!< entry points, and the widget (`fig_view3d_draw`: the item, the mouse, the render when something changed, the image)
!< drawn through figure_core only. The rasterizer, the camera and picking are figure_view3d_raster's; the colormaps
!< are the Fortran path's registry (figure_plot_colormaps). The textures are FIGURE's (`fig_texture_*`, path
!< independent). Private to the library; every procedure runs on the main thread (the drawing calls refuse tasks).
use, intrinsic :: iso_c_binding, only : c_associated, c_char, c_double, c_f_pointer, c_float, c_int, c_loc, &
                                        c_long_long, c_ptr
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, real32, real64
use figure_status, only : FIG_ERR_ARGUMENT, FIG_ERR_STATE, FIG_OK
use figure_hub_textures, only : loop_texture_create, loop_texture_destroy, loop_texture_update
use figure_cimgui_enums, only : ImGuiButtonFlags_MouseButtonLeft, ImGuiButtonFlags_MouseButtonMiddle, &
                                ImGuiButtonFlags_MouseButtonRight, ImGuiCol_WindowBg, ImGuiKey_MouseWheelX, &
                                ImGuiKey_MouseWheelY, ImGuiMod_Shift
use figure_core, only : core_active_id, core_content_region_avail, core_cursor_screen_pos, core_draw_image, &
                        core_draw_begin, core_draw_end, &
                        core_dummy, core_frame_count, core_get_id, core_has_context, core_invisible_button,   &
                        core_io_input, core_item_active, core_item_deactivated, core_item_hovered,            &
                        core_mouse_double_clicked, core_mouse_down, core_mouse_drag_delta, core_mouse_pos,    &
                        core_mouse_released, core_set_item_key_owner, core_style_color_rgba,                  &
                        core_texture_sampling, core_window_id
use figure_view3d_raster, only : v3_mesh, v3_mesh_slot, v3_pick, v3_plane, v3_view, v3_aspect, v3_basis,         &
                                 v3_cache_bytes, v3_cells_of, v3_cmap_check, v3_cmap_generation, v3_derive,     &
                                 v3_fail, v3_fit, v3_pick_at, v3_release_caches, v3_render, v3_view_projection, &
                                 c_pow, c_remainder, c_tan, DEG, IDLE_RELEASE, K_LINES, K_QUADS, K_SURFACE,     &
                                 K_TRIANGLES, MAX_PLANES, MAX_THREADS

implicit none
private
public :: fig_view3d_create, fig_view3d_destroy, fig_view3d_mesh, fig_view3d_scalar, fig_view3d_style
public :: fig_view3d_remove, fig_view3d_changed, fig_view3d_camera, fig_view3d_fit, fig_view3d_standard
public :: fig_view3d_move, fig_view3d_clip, fig_view3d_unclip, fig_view3d_draw, fig_view3d_pick, fig_view3d_image
public :: fig_view3d_info, fig_view3d_cache, fig_view3d_matrices, fig_view3d_widget, fig_view3d_overlay

type :: view_slot
   !< A view of the registry.
   integer(c_int)          :: handle = 0_c_int !< Handle.
   type(v3_view), pointer  :: v => null()      !< View.
endtype view_slot

type(view_slot), allocatable, save :: views(:)              !< The views (the first nviews).
integer(int32),               save :: nviews = 0_int32      !< Views.
integer(c_int),               save :: next_view = 1_c_int   !< Next handle.

character(len=*), parameter :: NOT_INIT = 'view3d: the view is not initialized' !< `V3_VIEW`'s message.
character(len=*), parameter :: NO_FIGURE = 'figure is not initialized'          !< No Dear ImGui context.

contains
   ! ---- registry -----------------------------------------------------------------------------------------------------

   recursive function find(handle) result(v)
   !< A view by handle (null if none).
   integer(c_int), intent(in) :: handle !< Handle.
   type(v3_view), pointer     :: v      !< View.
   integer(int32)             :: i      !< Counter.

   v => null()
   do i = 1_int32, nviews
      if (views(i)%handle == handle) then
         v => views(i)%v
         return
      endif
   enddo
   endfunction find

   recursive function find_mesh(v, id) result(m)
   !< A mesh by id (null if none).
   type(v3_view),  intent(in) :: v  !< View.
   integer(c_int), intent(in) :: id !< Mesh id.
   type(v3_mesh), pointer     :: m  !< Mesh.
   integer(int32)             :: i  !< Counter.

   m => null()
   do i = 1_int32, v%nmesh
      if (v%meshes(i)%m%id == id) then
         m => v%meshes(i)%m
         return
      endif
   enddo
   endfunction find_mesh

   recursive function itoa(i) result(s)
   !< An integer as text.
   integer(int64), intent(in)    :: i !< Value.
   character(len=:), allocatable :: s !< Text.
   character(len=24)             :: b !< Buffer.

   write(b, '(I0)') i
   s = trim(b)
   endfunction itoa

   ! ---- entry points -------------------------------------------------------------------------------------------------

   recursive function fig_view3d_create(threads, fast_moves, lighting, background, handle) result(status)
   !< A view: threads in [1, 16], fast moves and lighting (0 or 1), background RGB in [0, 1] or null (the style's).
   integer(c_int), intent(in)    :: threads    !< Threads.
   integer(c_int), intent(in)    :: fast_moves !< Half resolution while moving.
   integer(c_int), intent(in)    :: lighting   !< Lighting.
   type(c_ptr),    intent(in)    :: background !< `double[3]`, or null.
   integer(c_int), intent(inout) :: handle     !< View (0 on a failure).
   integer(c_int)                :: status     !< Status.
   type(v3_view), pointer        :: v          !< View.
   real(c_double), pointer       :: bg(:)      !< Background.
   type(view_slot), allocatable  :: grown(:)   !< Registry grown.
   integer(int32)                :: d          !< Channel.

   handle = 0_c_int
   if (threads < 1_c_int .or. threads > MAX_THREADS) then
      status = v3_fail(FIG_ERR_ARGUMENT, 'view3d: threads must be in [1, '//itoa(int(MAX_THREADS, int64))//']')
      return
   endif
   allocate(v)
   v%threads = int(threads, int32)
   v%fast_moves = fast_moves /= 0_c_int
   v%lighting = lighting /= 0_c_int
   if (c_associated(background)) then
      v%own_background = .true.
      call c_f_pointer(background, bg, [3])
      do d = 1_int32, 3_int32
         v%background(d) = real(anint(clamp64(bg(d)) * 255.0_real64), real32)
      enddo
   endif
   allocate(v%meshes(4))
   if (.not. allocated(views)) allocate(views(4))
   if (nviews == size(views, kind=int32)) then
      allocate(grown(2_int32 * nviews))
      grown(1:nviews) = views(1:nviews)
      if (allocated(views)) deallocate(views) ! its elements' components freed: nvfortran's move_alloc leaks them (#21)
      call move_alloc(grown, views)
   endif
   handle = next_view
   next_view = next_view + 1_c_int
   nviews = nviews + 1_int32
   views(nviews)%handle = handle
   views(nviews)%v => v
   status = FIG_OK
   endfunction fig_view3d_create

   recursive subroutine fig_view3d_destroy(handle)
   !< Release a view and its textures (a handle not known: nothing).
   integer(c_int), intent(in) :: handle !< View.
   integer(int32)             :: i, k   !< Counters.

   do i = 1_int32, nviews
      if (views(i)%handle /= handle) cycle
      associate(v => views(i)%v)
         if (v%tex_full /= 0_int64) call loop_texture_destroy(int(v%tex_full, c_long_long))
         if (v%tex_half /= 0_int64) call loop_texture_destroy(int(v%tex_half, c_long_long))
         do k = 1_int32, v%nmesh
            deallocate(v%meshes(k)%m)
         enddo
      endassociate
      deallocate(views(i)%v)
      do k = i, nviews - 1_int32 ! one by one: no overlapping array assignment (nvfortran's temporary)
         views(k)%handle = views(k + 1_int32)%handle
         views(k)%v => views(k + 1_int32)%v
      enddo
      views(nviews)%handle = 0_c_int
      views(nviews)%v => null()
      nviews = nviews - 1_int32
      return
   enddo
   endsubroutine fig_view3d_destroy

   recursive function fig_view3d_mesh(handle, kind, xyz, nv, conn, ncell, ni, nj, mesh) result(status)
   !< A mesh (kind 0 triangles, 1 quads, 2 structured surface, 3 lines), its arrays kept by address.
   integer(c_int),       intent(in)    :: handle !< View.
   integer(c_int),       intent(in)    :: kind   !< Kind.
   type(c_ptr),          intent(in)    :: xyz    !< `double[3 * nv]`.
   integer(c_long_long), intent(in)    :: nv     !< Vertices.
   type(c_ptr),          intent(in)    :: conn   !< `int[per * ncell]` (from 1), or null.
   integer(c_long_long), intent(in)    :: ncell  !< Cells.
   integer(c_int),       intent(in)    :: ni, nj !< A surface's nodes.
   integer(c_int),       intent(inout) :: mesh   !< Mesh id (0 on a failure).
   integer(c_int)                      :: status !< Status.
   type(v3_view), pointer              :: v      !< View.
   type(v3_mesh), pointer              :: m      !< Mesh.
   integer(int64)                      :: per    !< Connectivity per cell.

   v => find(handle)
   if (.not. associated(v)) then
      status = v3_fail(FIG_ERR_STATE, NOT_INIT)
      return
   endif
   mesh = 0_c_int
   if (kind < K_TRIANGLES .or. kind > K_LINES) then
      status = v3_fail(FIG_ERR_ARGUMENT, 'view3d: unknown mesh kind')
      return
   endif
   if (.not. c_associated(xyz) .or. nv < 0_c_long_long .or. ncell < 0_c_long_long .or. &
       nv > int(huge(1_int32), c_long_long)) then
      status = v3_fail(FIG_ERR_ARGUMENT, 'view3d: bad mesh sizes')
      return
   endif
   if ((kind == K_TRIANGLES .or. kind == K_QUADS) .and. .not. c_associated(conn) .and. ncell > 0_c_long_long) then
      status = v3_fail(FIG_ERR_ARGUMENT, 'view3d: the connectivity is missing')
      return
   endif
   if (kind == K_SURFACE .and. (ni < 2_c_int .or. nj < 2_c_int .or. int(ni, int64) * int(nj, int64) /= nv)) then
      status = v3_fail(FIG_ERR_ARGUMENT, 'view3d: a surface needs xyz(3, ni, nj) with ni, nj >= 2')
      return
   endif
   allocate(m)
   m%kind = int(kind, int32)
   call c_f_pointer(xyz, m%xyz, [3_int64 * int(nv, int64)])
   m%nv = int(nv, int64)
   m%has_conn = c_associated(conn)
   select case (kind)
   case (K_TRIANGLES)
      per = 3_int64
   case (K_QUADS)
      per = 4_int64
   case (K_LINES)
      per = 2_int64
   case default
      per = 0_int64
   endselect
   if (m%has_conn) call c_f_pointer(conn, m%conn, [per * int(ncell, int64)])
   m%ncell = int(ncell, int64)
   m%ni = int(ni, int32)
   m%nj = int(nj, int32)
   m%colormap = 'cividis'
   if (kind == K_LINES) m%color = 230.0_real32
   status = v3_derive(m)
   if (status /= FIG_OK) then
      deallocate(m)
      return
   endif
   m%id = v%next_mesh
   v%next_mesh = v%next_mesh + 1_int32
   mesh = int(m%id, c_int)
   call append(v, m)
   v%dirty = .true.
   endfunction fig_view3d_mesh

   recursive subroutine append(v, m)
   !< A mesh at the end of the view's list.
   type(v3_view),          intent(inout) :: v        !< View.
   type(v3_mesh), pointer, intent(in)    :: m        !< Mesh.

   if (v%nmesh == size(v%meshes, kind=int32)) call grow(v)
   v%nmesh = v%nmesh + 1_int32
   v%meshes(v%nmesh)%m => m
   endsubroutine append

   recursive subroutine grow(v)
   !< The mesh list's room doubled.
   type(v3_view), intent(inout) :: v !< View.
   integer(int32)               :: i !< Counter.
   type(v3_mesh_slot), allocatable :: t(:) !< Room.

   allocate(t(2_int32 * size(v%meshes, kind=int32)))
   do i = 1_int32, v%nmesh
      t(i)%m => v%meshes(i)%m
   enddo
   call move_alloc(t, v%meshes)
   endsubroutine grow

   recursive function fig_view3d_scalar(handle, mesh, scalar, n, on_cells) result(status)
   !< A mesh's scalar (null: none), per vertex or per cell, kept by address.
   integer(c_int),       intent(in) :: handle   !< View.
   integer(c_int),       intent(in) :: mesh     !< Mesh id.
   type(c_ptr),          intent(in) :: scalar   !< `double[n]`, or null.
   integer(c_long_long), intent(in) :: n        !< Values.
   integer(c_int),       intent(in) :: on_cells !< 1 per cell.
   integer(c_int)                   :: status   !< Status.
   type(v3_view), pointer           :: v        !< View.
   type(v3_mesh), pointer           :: m        !< Mesh.
   integer(int64)                   :: want     !< Values needed.

   v => find(handle)
   if (.not. associated(v)) then
      status = v3_fail(FIG_ERR_STATE, NOT_INIT)
      return
   endif
   m => find_mesh(v, mesh)
   if (.not. associated(m)) then
      status = v3_fail(FIG_ERR_ARGUMENT, 'view3d: unknown mesh '//itoa(int(mesh, int64)))
      return
   endif
   if (c_associated(scalar)) then
      if (on_cells /= 0_c_int) then
         want = v3_cells_of(m)
      else
         want = m%nv
      endif
      if (int(n, int64) /= want) then
         status = v3_fail(FIG_ERR_ARGUMENT, 'view3d: the scalar needs '//itoa(want)//' values (one per '// &
                          trim(merge('cell  ', 'vertex', on_cells /= 0_c_int))//'), got '//itoa(int(n, int64)))
         return
      endif
   endif
   m%has_scalar = c_associated(scalar)
   if (m%has_scalar) then
      m%nscalar = int(n, int64)
      call c_f_pointer(scalar, m%scalar, [m%nscalar])
   else
      m%nscalar = 0_int64
      m%scalar => null()
   endif
   m%on_cells = on_cells /= 0_c_int
   v%dirty = .true.
   status = v3_derive(m)
   endfunction fig_view3d_scalar

   recursive function fig_view3d_style(handle, mesh, colormap, colormap_len, set_range, vmin, vmax, color, edges, &
                                       edge_color, flat, visible) result(status)
   !< A mesh's style: colormap (length 0: kept), range (0 kept, 1 given, 2 the data's), colours (null: kept), flags
   !< (-1 kept).
   integer(c_int),   intent(in) :: handle       !< View.
   integer(c_int),   intent(in) :: mesh         !< Mesh id.
   character(len=*), intent(in) :: colormap     !< Colormap name.
   integer(c_int),   intent(in) :: colormap_len !< Its length.
   integer(c_int),   intent(in) :: set_range    !< Range mode.
   real(c_double),   intent(in) :: vmin, vmax   !< Range.
   type(c_ptr),      intent(in) :: color        !< `double[3]`, or null.
   integer(c_int),   intent(in) :: edges        !< Edges.
   type(c_ptr),      intent(in) :: edge_color   !< `double[3]`, or null.
   integer(c_int),   intent(in) :: flat         !< Flat shading.
   integer(c_int),   intent(in) :: visible      !< Visible.
   integer(c_int)                :: status      !< Status.
   type(v3_view), pointer        :: v           !< View.
   type(v3_mesh), pointer        :: m           !< Mesh.
   real(c_double), pointer       :: c(:)        !< A colour.
   logical                       :: rederive    !< Derive again.
   integer(int32)                :: d           !< Channel.

   v => find(handle)
   if (.not. associated(v)) then
      status = v3_fail(FIG_ERR_STATE, NOT_INIT)
      return
   endif
   m => find_mesh(v, mesh)
   if (.not. associated(m)) then
      status = v3_fail(FIG_ERR_ARGUMENT, 'view3d: unknown mesh '//itoa(int(mesh, int64)))
      return
   endif
   if (colormap_len > 0_c_int) then
      status = v3_cmap_check(colormap(1:colormap_len))
      if (status /= FIG_OK) return ! its message names the map
      m%colormap = colormap(1:colormap_len)
      m%table_ok = .false.
   endif
   if (set_range == 1_c_int) then
      if (.not. (vmax > vmin)) then
         status = v3_fail(FIG_ERR_ARGUMENT, 'view3d: the range needs vmax > vmin')
         return
      endif
      m%auto_range = .false.
      m%vmin = vmin
      m%vmax = vmax
   elseif (set_range == 2_c_int) then
      m%auto_range = .true.
      m%vmin = m%dmin
      m%vmax = m%dmax
   endif
   if (c_associated(color)) then
      call c_f_pointer(color, c, [3])
      do d = 1_int32, 3_int32
         m%color(d) = real(anint(clamp64(c(d)) * 255.0_real64), real32)
      enddo
   endif
   if (c_associated(edge_color)) then
      call c_f_pointer(edge_color, c, [3])
      do d = 1_int32, 3_int32
         m%edge_color(d) = real(anint(clamp64(c(d)) * 255.0_real64), real32)
      enddo
   endif
   rederive = .false.
   if (edges >= 0_c_int) then
      if ((edges /= 0_c_int) .neqv. m%edges) then
         m%edges = edges /= 0_c_int
         rederive = .true.
      endif
   endif
   if (flat >= 0_c_int) m%flat = flat /= 0_c_int
   if (visible >= 0_c_int) m%visible = visible /= 0_c_int
   v%dirty = .true.
   status = FIG_OK
   if (rederive) status = v3_derive(m)
   endfunction fig_view3d_style

   recursive function fig_view3d_remove(handle, mesh) result(status)
   !< Remove a mesh (0: every mesh).
   integer(c_int), intent(in) :: handle !< View.
   integer(c_int), intent(in) :: mesh   !< Mesh id.
   integer(c_int)             :: status !< Status.
   type(v3_view), pointer     :: v      !< View.
   integer(int32)             :: i, k   !< Counters.

   v => find(handle)
   if (.not. associated(v)) then
      status = v3_fail(FIG_ERR_STATE, NOT_INIT)
      return
   endif
   if (mesh == 0_c_int) then
      do i = 1_int32, v%nmesh
         deallocate(v%meshes(i)%m)
      enddo
      v%nmesh = 0_int32
   else
      k = 0_int32
      do i = 1_int32, v%nmesh
         if (v%meshes(i)%m%id == mesh) then
            k = i
            exit
         endif
      enddo
      if (k == 0_int32) then
         status = v3_fail(FIG_ERR_ARGUMENT, 'view3d: unknown mesh '//itoa(int(mesh, int64)))
         return
      endif
      deallocate(v%meshes(k)%m)
      do i = k, v%nmesh - 1_int32
         v%meshes(i)%m => v%meshes(i + 1_int32)%m
      enddo
      v%meshes(v%nmesh)%m => null()
      v%nmesh = v%nmesh - 1_int32
   endif
   call pick_none(v%hovered)
   call pick_none(v%clicked)
   v%nbases = 0_int32
   if (allocated(v%ids)) v%ids = -1_int32 ! no pick into a removed mesh before the next render
   v%dirty = .true.
   status = FIG_OK
   endfunction fig_view3d_remove

   recursive function fig_view3d_changed(handle, mesh) result(status)
   !< A mesh's data changed in place (0: every mesh).
   integer(c_int), intent(in) :: handle !< View.
   integer(c_int), intent(in) :: mesh   !< Mesh id.
   integer(c_int)             :: status !< Status.
   type(v3_view), pointer     :: v      !< View.
   integer(int32)             :: i      !< Counter.

   v => find(handle)
   if (.not. associated(v)) then
      status = v3_fail(FIG_ERR_STATE, NOT_INIT)
      return
   endif
   v%dirty = .true.
   do i = 1_int32, v%nmesh
      if (mesh == 0_c_int .or. v%meshes(i)%m%id == mesh) then
         status = v3_derive(v%meshes(i)%m)
         if (status /= FIG_OK) return
         if (mesh /= 0_c_int) return
      endif
   enddo
   status = FIG_OK
   if (mesh /= 0_c_int) status = v3_fail(FIG_ERR_ARGUMENT, 'view3d: unknown mesh '//itoa(int(mesh, int64)))
   endfunction fig_view3d_changed

   recursive function fig_view3d_camera(handle, set, mask, target, distance, azimuth, elevation, fov) result(status)
   !< The camera, set (set 1, the parts of mask: 1 target, 2 distance, 4 azimuth, 8 elevation, 16 fov) or read.
   integer(c_int), intent(in)    :: handle    !< View.
   integer(c_int), intent(in)    :: set       !< 1 set, 0 read.
   integer(c_int), intent(in)    :: mask      !< Parts set.
   real(c_double), intent(inout) :: target(3) !< Target.
   real(c_double), intent(inout) :: distance  !< Distance.
   real(c_double), intent(inout) :: azimuth   !< Azimuth [degrees].
   real(c_double), intent(inout) :: elevation !< Elevation [degrees].
   real(c_double), intent(inout) :: fov       !< Field of view [degrees].
   integer(c_int)                :: status    !< Status.
   type(v3_view), pointer        :: v         !< View.

   v => find(handle)
   if (.not. associated(v)) then
      status = v3_fail(FIG_ERR_STATE, NOT_INIT)
      return
   endif
   status = FIG_OK
   if (set /= 0_c_int) then
      if (btest(mask, 1)) then
         if (.not. (distance > 0.0_c_double)) then
            status = v3_fail(FIG_ERR_ARGUMENT, 'view3d: the distance must be positive')
            return
         endif
      endif
      if (btest(mask, 4)) then
         if (.not. (fov > 0.0_c_double .and. fov < 180.0_c_double)) then
            status = v3_fail(FIG_ERR_ARGUMENT, 'view3d: the field of view must be in (0, 180) degrees')
            return
         endif
      endif
      if (btest(mask, 3)) then
         if (.not. (abs(elevation) <= 90.0_c_double)) then
            status = v3_fail(FIG_ERR_ARGUMENT, 'view3d: the elevation must be in [-90, 90] degrees')
            return
         endif
      endif
      if (.not. v%camera_set) call v3_fit(v, v3_aspect(v))
      if (btest(mask, 0)) v%target = target
      if (btest(mask, 1)) v%distance = distance
      if (btest(mask, 2)) v%azimuth = azimuth
      if (btest(mask, 3)) v%elevation = elevation
      if (btest(mask, 4)) v%fov = fov
      v%camera_set = .true.
      v%dirty = .true.
   else
      if (.not. v%camera_set) call v3_fit(v, v3_aspect(v))
      target = v%target
      distance = v%distance
      azimuth = v%azimuth
      elevation = v%elevation
      fov = v%fov
   endif
   endfunction fig_view3d_camera

   recursive function fig_view3d_fit(handle) result(status)
   !< Fit the visible meshes in the view.
   integer(c_int), intent(in) :: handle !< View.
   integer(c_int)             :: status !< Status.
   type(v3_view), pointer     :: v      !< View.

   v => find(handle)
   if (.not. associated(v)) then
      status = v3_fail(FIG_ERR_STATE, NOT_INIT)
      return
   endif
   call v3_fit(v, v3_aspect(v))
   v%dirty = .true.
   status = FIG_OK
   endfunction fig_view3d_fit

   recursive function fig_view3d_standard(handle, which) result(status)
   !< A standard view, fitted: 0 +x, 1 -x, 2 +y, 3 -y, 4 +z, 5 -z.
   integer(c_int), intent(in) :: handle !< View.
   integer(c_int), intent(in) :: which  !< Which.
   integer(c_int)             :: status !< Status.
   real(real64), parameter    :: AZ(0:5) = [0.0_real64, 180.0_real64, 90.0_real64, -90.0_real64, -90.0_real64, &
                                            -90.0_real64] !< Azimuths.
   real(real64), parameter    :: EL(0:5) = [0.0_real64, 0.0_real64, 0.0_real64, 0.0_real64, 90.0_real64, &
                                            -90.0_real64] !< Elevations.
   type(v3_view), pointer     :: v      !< View.

   v => find(handle)
   if (.not. associated(v)) then
      status = v3_fail(FIG_ERR_STATE, NOT_INIT)
      return
   endif
   if (which < 0_c_int .or. which > 5_c_int) then
      status = v3_fail(FIG_ERR_ARGUMENT, 'view3d: unknown standard view')
      return
   endif
   v%azimuth = AZ(which)
   v%elevation = EL(which)
   call v3_fit(v, v3_aspect(v))
   v%dirty = .true.
   status = FIG_OK
   endfunction fig_view3d_standard

   recursive function fig_view3d_move(handle, d_azimuth, d_elevation, pan_right, pan_up, zoom) result(status)
   !< Move the camera: orbit, pan, zoom.
   integer(c_int), intent(in) :: handle      !< View.
   real(c_double), intent(in) :: d_azimuth   !< Azimuth change [degrees].
   real(c_double), intent(in) :: d_elevation !< Elevation change [degrees].
   real(c_double), intent(in) :: pan_right   !< Pan along the screen's right [world units].
   real(c_double), intent(in) :: pan_up      !< Pan along the screen's up [world units].
   real(c_double), intent(in) :: zoom        !< Zoom factor.
   integer(c_int)             :: status      !< Status.
   type(v3_view), pointer     :: v           !< View.
   real(real64)               :: f(3), r(3), u(3), e !< Basis, elevation.
   integer(int32)             :: d           !< Axis.

   v => find(handle)
   if (.not. associated(v)) then
      status = v3_fail(FIG_ERR_STATE, NOT_INIT)
      return
   endif
   if (.not. (zoom > 0.0_c_double)) then
      status = v3_fail(FIG_ERR_ARGUMENT, 'view3d: the zoom factor must be positive')
      return
   endif
   if (.not. v%camera_set) call v3_fit(v, v3_aspect(v))
   v%azimuth = c_remainder(v%azimuth + d_azimuth, 360.0_real64)
   e = v%elevation + d_elevation
   if (e < -90.0_real64) then
      e = -90.0_real64
   elseif (90.0_real64 < e) then
      e = 90.0_real64
   endif
   v%elevation = e
   call v3_basis(v, f, r, u)
   do d = 1_int32, 3_int32
      v%target(d) = v%target(d) + (pan_right * r(d) + pan_up * u(d))
   enddo
   v%distance = v%distance / zoom
   v%camera_set = .true.
   v%dirty = .true.
   status = FIG_OK
   endfunction fig_view3d_move

   recursive function fig_view3d_clip(handle, normal, point) result(status)
   !< Add a clipping plane.
   integer(c_int), intent(in) :: handle    !< View.
   real(c_double), intent(in) :: normal(3) !< Normal (toward the part kept).
   real(c_double), intent(in) :: point(3)  !< A point of the plane.
   integer(c_int)             :: status    !< Status.
   type(v3_view), pointer     :: v         !< View.
   real(real64)               :: s         !< The normal's length.
   type(v3_plane)             :: p         !< Plane.
   integer(int32)             :: d         !< Axis.

   v => find(handle)
   if (.not. associated(v)) then
      status = v3_fail(FIG_ERR_STATE, NOT_INIT)
      return
   endif
   if (v%nplanes >= MAX_PLANES) then
      status = v3_fail(FIG_ERR_ARGUMENT, 'view3d: at most '//itoa(int(MAX_PLANES, int64))//' clipping planes')
      return
   endif
   s = sqrt((normal(1) * normal(1) + normal(2) * normal(2)) + normal(3) * normal(3))
   if (.not. (s > 0.0_real64)) then
      status = v3_fail(FIG_ERR_ARGUMENT, "view3d: the plane's normal is zero")
      return
   endif
   do d = 1_int32, 3_int32
      p%n(d) = normal(d) / s
   enddo
   p%c = (p%n(1) * point(1) + p%n(2) * point(2)) + p%n(3) * point(3)
   v%nplanes = v%nplanes + 1_int32
   v%planes(v%nplanes) = p
   v%dirty = .true.
   status = FIG_OK
   endfunction fig_view3d_clip

   recursive function fig_view3d_unclip(handle) result(status)
   !< Remove the clipping planes.
   integer(c_int), intent(in) :: handle !< View.
   integer(c_int)             :: status !< Status.
   type(v3_view), pointer     :: v      !< View.

   v => find(handle)
   if (.not. associated(v)) then
      status = v3_fail(FIG_ERR_STATE, NOT_INIT)
      return
   endif
   if (v%nplanes > 0_int32) v%dirty = .true.
   v%nplanes = 0_int32
   status = FIG_OK
   endfunction fig_view3d_unclip

   recursive function fig_view3d_draw(handle, id, id_len, width, height) result(status)
   !< Draw the view as a widget at the cursor (rendered when something changed): `fig_view3d_draw`, through figure_core.
   integer(c_int),   intent(in) :: handle !< View.
   character(len=*), intent(in) :: id     !< Widget ID.
   integer(c_int),   intent(in) :: id_len !< Its length.
   real(c_double),   intent(in) :: width  !< Width [pixels] (<= 0: from the available region).
   real(c_double),   intent(in) :: height !< Height [pixels] (<= 0: from the available region).
   integer(c_int)               :: status !< Status.
   type(v3_view), pointer       :: v      !< View.
   real(real64)                 :: ax, ay, x64, y64, dx64, dy64, wheel, wheel_h, drag(5), unit !< Values of figure_core.
   real(real32)                 :: w, h, p0(2), mouse(2), dx, dy, ddx, ddy !< Size, corner, pointer, delta, drag.
   integer(int32)               :: iw, ih, frame, key_mods, i, rw, rh !< Size, frame, mods, counter, render size.
   integer(int32)               :: gen    !< The registry's generation.
   integer(int32)               :: n      !< The ID's length.
   logical                      :: over_cube, overlay, hovered, active, deactivated, drag_drop, moved, pan !< State.
   logical                      :: fast   !< Moving fast (half resolution).
   integer(int64)               :: tex    !< The texture shown.

   v => find(handle)
   if (.not. associated(v)) then
      status = v3_fail(FIG_ERR_STATE, NOT_INIT)
      return
   endif
   if (.not. core_has_context()) then
      status = v3_fail(FIG_ERR_STATE, NO_FIGURE)
      return
   endif
   n = max(id_len, 0_c_int) ! (no associate name for the substring: nvfortran 26.9 passes it with length 0)
   call core_content_region_avail(ax, ay)
   w = real(width, real32)
   h = real(height, real32)
   if (w <= 0.0_real32) w = max1(real(ax, real32) + w)
   if (h <= 0.0_real32) h = max1(real(ay, real32) + h)
   iw = max(1_int32, int(w, int32))
   ih = max(1_int32, int(h, int32))
   call core_cursor_screen_pos(x64, y64)
   p0 = [real(x64, real32), real(y64, real32)]
   ! the mouse over the view cube, or over a gizmo (or using one) in the last frame: the gizmos', not the view's,
   ! unless the view is being dragged (then an item without an id: no press activates it, the mouse does not hover)
   frame = core_frame_count()
   call core_mouse_pos(x64, y64)
   mouse = [real(x64, real32), real(y64, real32)]
   over_cube = v%cube_frame >= frame - 1_int32
   if (over_cube) over_cube = mouse(1) >= p0(1) + v%cube_min(1) .and. mouse(1) < p0(1) + v%cube_max(1) .and. &
                              mouse(2) >= p0(2) + v%cube_min(2) .and. mouse(2) < p0(2) + v%cube_max(2)
   overlay = over_cube .or. v%overlay_frame >= frame - 1_int32
   if (overlay) overlay = core_active_id() /= core_get_id(id(1:n))
   if (overlay) then
      call core_dummy(real(iw, real64), real(ih, real64))
   else
      if (core_invisible_button(id(1:n), real(iw, real64), real(ih, real64), &
                                ior(ior(ImGuiButtonFlags_MouseButtonLeft, ImGuiButtonFlags_MouseButtonRight), &
                                    ImGuiButtonFlags_MouseButtonMiddle))) continue
      ! the wheel is the view's while the pointer is over it (a scrolling window holding it does not scroll)
      call core_set_item_key_owner(ImGuiKey_MouseWheelY)
      call core_set_item_key_owner(ImGuiKey_MouseWheelX)
   endif
   v%image_pos = p0
   v%image_frame = frame
   v%image_window = core_window_id()
   call core_io_input(dx64, dy64, wheel, wheel_h, drag, key_mods, drag_drop)
   dx = real(dx64, real32)
   dy = real(dy64, real32)
   hovered = .false.
   active = .false.
   deactivated = .false.
   if (.not. overlay) then
      hovered = core_item_hovered()
      active = core_item_active()
      deactivated = core_item_deactivated()
   endif
   if (iw /= v%vw .or. ih /= v%vh) then
      v%vw = iw
      v%vh = ih
      v%dirty = .true.
   endif
   call style_background(v)
   gen = int(v3_cmap_generation(), int32)
   if (v%colormaps /= gen) then ! a colormap was edited (ig_gradient_edit): its tables again
      v%colormaps = gen
      do i = 1_int32, v%nmesh
         v%meshes(i)%m%table_ok = .false.
      enddo
      v%dirty = .true.
   endif
   ! the mouse
   moved = v%cube_moved
   v%cube_moved = .false.
   if (.not. v%camera_set .and. v%nmesh > 0_int32) call v3_fit(v, real(iw, real64) / real(ih, real64))
   if (active .and. (dx /= 0.0_real32 .or. dy /= 0.0_real32)) then
      pan = core_mouse_down(1_int32) .or. core_mouse_down(2_int32)
      if (.not. pan) pan = core_mouse_down(0_int32) .and. iand(key_mods, ImGuiMod_Shift) /= 0_int32
      if (pan) then
         unit = ((2.0_real64 * v%distance) * c_tan((0.5_real64 * v%fov) * DEG)) / real(ih, real64) ! world per pixel
         status = fig_view3d_move(handle, 0.0_real64, 0.0_real64, real(-dx, real64) * unit, real(dy, real64) * unit, &
                                  1.0_real64)
      elseif (core_mouse_down(0_int32)) then
         status = fig_view3d_move(handle, -0.4_real64 * real(dx, real64), 0.4_real64 * real(dy, real64), 0.0_real64, &
                                  0.0_real64, 1.0_real64)
      endif
      moved = .true.
   endif
   if (hovered .and. wheel /= 0.0_real64) then
      status = fig_view3d_move(handle, 0.0_real64, 0.0_real64, 0.0_real64, 0.0_real64, c_pow(1.1_real64, wheel))
      moved = .true.
   endif
   if (hovered) then
      if (core_mouse_double_clicked(0_int32)) then
         call v3_fit(v, real(iw, real64) / real(ih, real64))
         v%dirty = .true.
      endif
   endif
   ! a drag held still for a frame stays at half resolution (no render) until it moves again or is released
   fast = (moved .or. (active .and. v%half)) .and. v%fast_moves .and. iw >= 2_int32 .and. ih >= 2_int32
   v%moving = fast
   if (v%dirty .or. (v%half .and. .not. fast)) then
      rw = merge(iw / 2_int32, iw, fast)
      rh = merge(ih / 2_int32, ih, fast)
      call v3_render(v, rw, rh, fast)
      if (fast) then
         status = ensure_texture(v%tex_half, v%tex_half_w, v%tex_half_h, rw, rh, 1_c_int)
         if (status == FIG_OK) status = upload(v%tex_half, rw, rh, v%rgba)
      else
         status = ensure_texture(v%tex_full, v%tex_full_w, v%tex_full_h, rw, rh, 0_c_int)
         if (status == FIG_OK) status = upload(v%tex_full, rw, rh, v%rgba)
      endif
      if (status /= FIG_OK) return
      v%dirty = .false.
      v%idle_draws = 0_int32
   else
      v%idle_draws = v%idle_draws + 1_int32
      if (v%idle_draws == IDLE_RELEASE) call v3_release_caches(v)
   endif
   ! the image
   tex = merge(v%tex_half, v%tex_full, v%half)
   if (tex /= 0_int64) then ! on the current window's list: bound first (figure_core's draw lists stay bound)
      call core_draw_begin()
      call core_texture_sampling(.true.)
      call core_draw_image(tex, real(p0(1), real64), real(p0(2), real64), real(p0(1) + real(iw, real32), real64), &
                           real(p0(2) + real(ih, real32), real64))
      call core_texture_sampling(.false.)
      call core_draw_end()
   endif
   ! picking: the hovered element, and the one clicked (a release without a drag)
   if (hovered) then
      v%hovered = v3_pick_at(v, real(mouse(1) - p0(1), real64), real(mouse(2) - p0(2), real64))
   else
      call pick_none(v%hovered)
   endif
   call pick_none(v%clicked)
   if (deactivated .and. hovered) then
      if (core_mouse_released(0_int32)) then
         call core_mouse_drag_delta(0_int32, x64, y64, lock=0.0_real64)
         ddx = real(x64, real32)
         ddy = real(y64, real32)
         if (ddx * ddx + ddy * ddy <= 9.0_real32) v%clicked = v%hovered
      endif
   endif
   status = FIG_OK
   endfunction fig_view3d_draw

   recursive function fig_view3d_pick(handle, what, x, y, hit, mesh, element, point) result(status)
   !< The element at a pixel of the last render (what 0), hovered (1) or clicked (2) at the last draw.
   integer(c_int),       intent(in)    :: handle   !< View.
   integer(c_int),       intent(in)    :: what     !< Which.
   real(c_double),       intent(in)    :: x, y     !< Pixel [pixels, from the widget's corner].
   integer(c_int),       intent(inout) :: hit      !< 1 hit.
   integer(c_int),       intent(inout) :: mesh     !< Mesh id.
   integer(c_long_long), intent(inout) :: element  !< Element (from 1).
   real(c_double),       intent(inout) :: point(3) !< Point hit.
   integer(c_int)                      :: status   !< Status.
   type(v3_view), pointer              :: v        !< View.
   type(v3_pick)                       :: p        !< Pick.

   v => find(handle)
   if (.not. associated(v)) then
      status = v3_fail(FIG_ERR_STATE, NOT_INIT)
      return
   endif
   select case (what)
   case (1_c_int)
      p = v%hovered
   case (2_c_int)
      p = v%clicked
   case default
      p = v3_pick_at(v, x, y)
   endselect
   hit = int(p%hit, c_int)
   mesh = int(p%mesh, c_int)
   element = int(p%element, c_long_long)
   point = p%point
   status = FIG_OK
   endfunction fig_view3d_pick

   recursive function fig_view3d_image(handle, rgba, cap, width, height) result(status)
   !< The last render's size and (rgba not null) its pixels.
   integer(c_int),       intent(in)    :: handle !< View.
   type(c_ptr),          intent(in)    :: rgba   !< `unsigned char[cap]`, or null.
   integer(c_long_long), intent(in)    :: cap    !< Its room [bytes].
   integer(c_int),       intent(inout) :: width  !< Width [pixels].
   integer(c_int),       intent(inout) :: height !< Height [pixels].
   integer(c_int)                      :: status !< Status.
   type(v3_view), pointer              :: v      !< View.
   integer(int8), pointer              :: px(:)  !< The caller's pixels.
   integer(int64)                      :: n      !< Bytes.

   v => find(handle)
   if (.not. associated(v)) then
      status = v3_fail(FIG_ERR_STATE, NOT_INIT)
      return
   endif
   width = int(v%rw, c_int)
   height = int(v%rh, c_int)
   status = FIG_OK
   if (.not. c_associated(rgba)) return
   n = 0_int64
   if (allocated(v%rgba)) n = size(v%rgba, kind=int64)
   if (int(cap, int64) < n) then
      status = v3_fail(FIG_ERR_ARGUMENT, 'view3d: the image array is too small')
      return
   endif
   if (n == 0_int64) return
   call c_f_pointer(rgba, px, [n])
   px = v%rgba
   endfunction fig_view3d_image

   recursive function fig_view3d_info(handle, renders, ms, width, height, half) result(status)
   !< Renders so far, the last one's time, size and resolution.
   integer(c_int), intent(in)    :: handle  !< View.
   integer(c_int), intent(inout) :: renders !< Renders.
   real(c_double), intent(inout) :: ms      !< The last one's time [ms].
   integer(c_int), intent(inout) :: width   !< Its width [pixels].
   integer(c_int), intent(inout) :: height  !< Its height [pixels].
   integer(c_int), intent(inout) :: half    !< 1 at half resolution.
   integer(c_int)                :: status  !< Status.
   type(v3_view), pointer        :: v       !< View.

   v => find(handle)
   if (.not. associated(v)) then
      status = v3_fail(FIG_ERR_STATE, NOT_INIT)
      return
   endif
   renders = int(v%renders, c_int)
   ms = v%ms
   width = int(v%rw, c_int)
   height = int(v%rh, c_int)
   half = merge(1_c_int, 0_c_int, v%half)
   status = FIG_OK
   endfunction fig_view3d_info

   recursive function fig_view3d_cache(handle, bytes) result(status)
   !< The per-render caches' bytes.
   integer(c_int),       intent(in)    :: handle !< View.
   integer(c_long_long), intent(inout) :: bytes  !< Bytes.
   integer(c_int)                      :: status !< Status.
   type(v3_view), pointer              :: v      !< View.

   v => find(handle)
   if (.not. associated(v)) then
      status = v3_fail(FIG_ERR_STATE, NOT_INIT)
      return
   endif
   bytes = int(v3_cache_bytes(v), c_long_long)
   status = FIG_OK
   endfunction fig_view3d_cache

   recursive function fig_view3d_matrices(handle, view, projection) result(status)
   !< The camera's view and projection matrices (column-major 4 x 4) for the widget's size.
   integer(c_int), intent(in)    :: handle         !< View.
   real(c_double), intent(inout) :: view(16)       !< View matrix.
   real(c_double), intent(inout) :: projection(16) !< Projection matrix.
   integer(c_int)                :: status         !< Status.
   type(v3_view), pointer        :: v              !< View.

   v => find(handle)
   if (.not. associated(v)) then
      status = v3_fail(FIG_ERR_STATE, NOT_INIT)
      return
   endif
   if (.not. v%camera_set) call v3_fit(v, v3_aspect(v))
   call v3_view_projection(v, max(v%vw, 1_int32), max(v%vh, 1_int32), view, projection)
   status = FIG_OK
   endfunction fig_view3d_matrices

   recursive function fig_view3d_widget(handle, drawn, rect) result(status)
   !< The view's widget as drawn last: drawn 1 in this frame and the current window; rect its pixel x, y, width,
   !< height.
   integer(c_int), intent(in)    :: handle  !< View.
   integer(c_int), intent(inout) :: drawn   !< Drawn in this frame and window.
   real(c_double), intent(inout) :: rect(4) !< Its rectangle.
   integer(c_int)                :: status  !< Status.
   type(v3_view), pointer        :: v       !< View.

   v => find(handle)
   if (.not. associated(v)) then
      status = v3_fail(FIG_ERR_STATE, NOT_INIT)
      return
   endif
   drawn = 0_c_int
   if (.not. core_has_context()) then
      status = v3_fail(FIG_ERR_STATE, NO_FIGURE)
      return
   endif
   if (v%image_frame == core_frame_count()) then
      if (v%image_window == core_window_id()) drawn = 1_c_int
   endif
   rect = [real(v%image_pos(1), c_double), real(v%image_pos(2), c_double), real(v%vw, c_double), real(v%vh, c_double)]
   status = FIG_OK
   endfunction fig_view3d_widget

   recursive function fig_view3d_overlay(handle, what, cube) result(status)
   !< What the gizmos tell the view (bits of what): 1 the cube's rectangle (relative to the image), 2 an overlay over
   !< the view on this frame, 4 the cube turned the camera.
   integer(c_int), intent(in) :: handle  !< View.
   integer(c_int), intent(in) :: what    !< Bits.
   real(c_double), intent(in) :: cube(4) !< The cube's min x, y, max x, y.
   integer(c_int)             :: status  !< Status.
   type(v3_view), pointer     :: v       !< View.
   integer(int32)             :: frame   !< Frame.

   v => find(handle)
   if (.not. associated(v)) then
      status = v3_fail(FIG_ERR_STATE, NOT_INIT)
      return
   endif
   if (.not. core_has_context()) then
      status = v3_fail(FIG_ERR_STATE, NO_FIGURE)
      return
   endif
   frame = core_frame_count()
   if (btest(what, 0)) then
      v%cube_min = [real(cube(1), real32), real(cube(2), real32)]
      v%cube_max = [real(cube(3), real32), real(cube(4), real32)]
      v%cube_frame = frame
   endif
   if (btest(what, 1)) v%overlay_frame = frame
   if (btest(what, 2)) v%cube_moved = .true.
   status = FIG_OK
   endfunction fig_view3d_overlay

   ! ---- helpers ------------------------------------------------------------------------------------------------------

   pure function clamp64(x) result(y)
   !< `std::clamp(x, 0.0, 1.0)`.
   real(real64), intent(in) :: x !< Value.
   real(real64)             :: y !< Clamped.

   y = x
   if (x < 0.0_real64) then
      y = 0.0_real64
   elseif (1.0_real64 < x) then
      y = 1.0_real64
   endif
   endfunction clamp64

   pure function max1(x) result(y)
   !< `std::max(1.0f, x)`.
   real(real32), intent(in) :: x !< Value.
   real(real32)             :: y !< Result.

   y = 1.0_real32
   if (1.0_real32 < x) y = x
   endfunction max1

   recursive subroutine style_background(v)
   !< The background from the style's window colour, unless the view has its own (a change renders again).
   type(v3_view), intent(inout) :: v        !< View.
   real(real64)                 :: c(4)     !< The style's colour.
   real(real32)                 :: bg(3), x !< Background, a channel.
   integer(int32)               :: d        !< Channel.

   if (v%own_background) return
   call core_style_color_rgba(ImGuiCol_WindowBg, c)
   do d = 1_int32, 3_int32
      x = real(c(d), real32)
      if (x < 0.0_real32) then
         x = 0.0_real32
      elseif (1.0_real32 < x) then
         x = 1.0_real32
      endif
      bg(d) = anint(x * 255.0_real32)
   enddo
   if (bg(1) /= v%background(1) .or. bg(2) /= v%background(2) .or. bg(3) /= v%background(3)) then
      v%background = bg
      v%dirty = .true.
   endif
   endsubroutine style_background

   recursive function ensure_texture(id, tw, th, w, h, smooth) result(status)
   !< A texture of w x h pixels (made again when the size changed).
   integer(int64), intent(inout) :: id     !< Texture.
   integer(int32), intent(inout) :: tw, th !< Its size.
   integer(int32), intent(in)    :: w, h   !< Size wanted.
   integer(c_int), intent(in)    :: smooth !< Linear filtering.
   integer(c_int)                :: status !< Status.
   integer(c_long_long)          :: t      !< New texture.

   status = FIG_OK
   if (id /= 0_int64 .and. tw == w .and. th == h) return
   if (id /= 0_int64) call loop_texture_destroy(int(id, c_long_long))
   id = 0_int64
   tw = 0_int32
   th = 0_int32
   t = 0_c_long_long
   status = loop_texture_create(int(w, c_int), int(h, c_int), smooth, t)
   id = int(t, int64)
   if (status /= FIG_OK) return
   tw = w
   th = h
   endfunction ensure_texture
   recursive function upload(tex, w, h, px) result(status)
   !< A render's pixels into its texture (`fig_texture_update`).
   integer(int64), intent(in)         :: tex    !< Texture.
   integer(int32), intent(in)         :: w, h   !< Size [pixels].
   integer(int8),  intent(in), target :: px(:)  !< Pixels, RGBA.
   integer(c_int)                     :: status !< Status.

   status = loop_texture_update(int(tex, c_long_long), int(w, c_int), int(h, c_int), c_loc(px))
   endfunction upload
   pure subroutine pick_none(p)
   !< No pick (component by component: nvfortran 26.9 left `point` partly set when assigned `v3_pick()`).
   type(v3_pick), intent(inout) :: p !< Pick.

   p%hit = 0_int32
   p%mesh = 0_int32
   p%element = 0_int64
   p%point(1) = 0.0_real64
   p%point(2) = 0.0_real64
   p%point(3) = 0.0_real64
   endsubroutine pick_none
endmodule figure_view3d_native
