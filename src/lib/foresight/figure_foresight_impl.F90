!< figure_foresight_impl, the procedures of figure_foresight.
submodule (figure_foresight) figure_foresight_impl
!< figure_foresight_impl, the procedures of figure_foresight.
!<
!< The views of `ig_foresight` are kept here, by the id of their label in the window's id stack (figure_core's
!< `core_get_id`), for the program's life (as Dear ImGui keeps a window's state).
!<
!< The interaction maps the pointer to a panel's data through the panel's `axes_view` as the device recorded it on the
!< page drawn (its plot area in page pixels, the axes' values at their start and end): a value at the fraction t of an
!< axis is a + t (b - a) in the axis's space (log10 of the values on a logarithmic axis). A change writes the panel's
!< plot ranges (`axis_object`'s `plot_min`, `plot_max`: gnuplot's `plot [a:b]`, over the user's ranges), the figure's
!< own kept in `homes` for the reset; the device's panels are the figure's panels that are drawn (a multiplot's panels
!< without series are not), in order.
use, intrinsic :: iso_c_binding, only : c_float
use, intrinsic :: iso_fortran_env, only : int8, int64
use figure_base, only : figure_fail, figure_time
use figure_canvas, only : ig_canvas, ig_draw_rect, ig_draw_text
use figure_core, only : core_draw_begin, core_draw_end, core_draw_image, core_framebuffer_scale, core_get_id,   &
                        core_offscreen_begin, core_offscreen_frame, core_text_size, core_texture_sampling, &
                        CORE_LAYER_OFFSCREEN, CORE_LAYER_WINDOW
use figure_render, only : render_frame
use figure_render_cpu, only : cpu_renderer
use figure_texture, only : texture_ref
use figure_im_types, only : im_texture_ref
use figure_status, only : FIG_ERR_ARGUMENT, FIG_ERR_FAILED, FIG_ERR_STATE, FIG_OK
use foresight_fingerprint, only : file_fingerprint
use foresight_axis, only : axis_object
use foresight_backend, only : axes_view
use foresight_format, only : c_real
use penf, only : I4P, R8P

implicit none

type(foresight_view), allocatable, target, save :: views(:)          !< `ig_foresight`'s views.
integer(int32),       allocatable,         save :: keys(:)           !< Their labels' ids.
integer(int32),                            save :: nviews = 0_int32  !< Views kept.
type(cpu_renderer),                        save :: painter           !< Draws the pictures of the pages (#17 2.6).
type(render_frame),                        save :: offscreen         !< A page's list as the painter reads it.
integer(int8),        allocatable,         save :: rgb(:)            !< A picture as the painter draws it ...
integer(int8),        allocatable,         save :: rgba(:,:,:)       !< ... and as its texture takes it.

contains
   module subroutine fv_draw(self, label, fig, width, height, changed, interactive, stat)
   class(foresight_view), intent(inout)         :: self    !< View.
   character(len=*),      intent(in)            :: label   !< The area's id (unique in the window, not shown).
   type(figure_object),   intent(inout)         :: fig     !< The figure.
   real(real64),          intent(in),  optional :: width   !< Width [pixels] (<= 0: the space left plus it).
   real(real64),          intent(in),  optional :: height  !< Height [pixels] (<= 0: the space left plus it).
   logical,               intent(in),  optional :: changed !< The figure changed since the last frame.
   logical,               intent(in),  optional :: interactive !< Zoom, pan and readout (default the view's).
   integer(int32),        intent(out), optional :: stat    !< Status.
   character(len=:), allocatable                :: iomsg   !< foresight's message.
   real(real64)                                 :: w, h    !< The area's size asked [pixels].
   real(R8P)                                    :: page(2) !< The figure's own page size [pixels].
   real(real64)                                 :: t0      !< Clock at the layout's start [s].
   integer(int32)                               :: s       !< Status.
   integer(int32)                               :: ios     !< foresight's status.
   logical                                      :: again   !< Lay out again.
   logical                                      :: live    !< Interactive.

   if (present(stat)) stat = FIG_OK
   w = real(fig%width, real64)
   h = real(fig%height, real64)
   if (present(width)) w = width
   if (present(height)) h = height
   call ig_canvas(label, w, h, self%event, stat=s)
   if (s /= FIG_OK) then
      call figure_fail(int(s), 'ig_foresight: '//trim(label)//': the area was refused', stat)
      return
   endif
   again = .not. self%valid .or. any(abs(self%event%size - self%laid) > 0.5_real64)
   if (present(changed)) again = again .or. changed
   live = self%interactive
   if (present(interactive)) live = interactive
   ! the mouse over the page drawn last: its panels' ranges changed, the figure laid out again
   if (live .and. .not. again) call interact(self, fig, again)
   if (again) then
      ! the page at the area's size, laid out by foresight and recorded by the device as it draws it
      t0 = figure_time()
      page = [fig%width, fig%height]
      fig%width = real(self%event%size(1), R8P)
      fig%height = real(self%event%size(2), R8P)
      self%device%origin = real(self%event%origin, R8P)
      self%device%zoom = 1.0_R8P
      self%device%recording = .true.
      call fig%draw(self%device, iostat=ios, iomsg=iomsg)
      fig%width = page(1)
      fig%height = page(2)
      self%renders = self%renders + 1_int32
      self%render_seconds = figure_time() - t0
      self%valid = ios == 0
      self%laid = self%event%size
      self%picture_valid = .false.
      if (ios /= 0) then
         if (.not. allocated(iomsg)) iomsg = 'the figure was not drawn'
         call figure_fail(FIG_ERR_FAILED, 'ig_foresight: '//trim(label)//': '//iomsg, stat)
         return
      endif
   elseif (.not. from_picture(self)) then
      call self%device%replay(real(self%event%origin, R8P))
   endif
   if (live) call overlay(self)
   endsubroutine fv_draw

   module subroutine fv_invalidate(self)
   class(foresight_view), intent(inout) :: self !< View.

   self%valid = .false.
   endsubroutine fv_invalidate

   module subroutine fv_release(self)
   class(foresight_view), intent(inout) :: self !< View.

   call self%device%release()
   if (self%picture%is_initialized()) call self%picture%destroy()
   self%picture_valid = .false.
   self%valid = .false.
   self%laid = -1.0_real64
   self%zoomed = .false.
   self%turned = .false.
   self%drag_panel = 0_int32
   self%box_panel = 0_int32
   self%turn_panel = 0_int32
   if (allocated(self%homes)) deallocate(self%homes)
   if (allocated(self%views)) deallocate(self%views)
   endsubroutine fv_release

   module subroutine ig_foresight(label, fig, width, height, changed, interactive, stat)
   character(len=*),    intent(in)            :: label   !< The area's id (unique in the window, not shown).
   type(figure_object), intent(inout)         :: fig     !< The figure.
   real(real64),        intent(in),  optional :: width   !< Width [pixels] (<= 0: the space left plus it).
   real(real64),        intent(in),  optional :: height  !< Height [pixels] (<= 0: the space left plus it).
   logical,             intent(in),  optional :: changed !< The figure changed since the last frame.
   logical,             intent(in),  optional :: interactive !< Zoom, pan and readout (default true).
   integer(int32),      intent(out), optional :: stat    !< Status.
   type(foresight_view), allocatable          :: grown(:) !< Views, more room.
   integer(int32), allocatable                :: grown_keys(:) !< Their ids, more room.
   integer(int32)                             :: key     !< The label's id.
   integer(int32)                             :: k       !< View.

   key = core_get_id(label)
   do k = 1_int32, nviews
      if (keys(k) == key) exit
   enddo
   if (k > nviews) then
      if (.not. allocated(views)) then
         allocate(views(4), keys(4))
      elseif (nviews == size(views, kind=int32)) then
         allocate(grown(2 * nviews), grown_keys(2 * nviews))
         grown(1:nviews) = views(1:nviews)
         grown_keys(1:nviews) = keys(1:nviews)
         call move_alloc(grown, views)
         call move_alloc(grown_keys, keys)
      endif
      nviews = nviews + 1_int32
      k = nviews
      keys(k) = key
   endif
   call views(k)%draw(label, fig, width=width, height=height, changed=changed, interactive=interactive, stat=stat)
   endsubroutine ig_foresight

   ! a script followed

   module subroutine fv_script(self, file, stat)
   class(foresight_view), intent(inout)         :: self !< View.
   character(len=*),      intent(in)            :: file !< The script.
   integer(int32),        intent(out), optional :: stat !< Status.
   character(len=:), allocatable                :: iomsg !< foresight's message.
   integer(int32)                               :: ios  !< foresight's status.

   if (present(stat)) stat = FIG_OK
   self%script_file = file
   call self%release()
   call run_script(self, ios, iomsg)
   if (ios /= 0_int32) call figure_fail(FIG_ERR_FAILED, 'foresight_view%script: '//file//': '//iomsg, stat)
   endsubroutine fv_script

   module subroutine fv_follow(self, mode, stat)
   class(foresight_view), intent(inout)         :: self !< View.
   character(len=*),      intent(in)            :: mode !< `'keep'` or `'follow'`.
   integer(int32),        intent(out), optional :: stat !< Status.

   if (present(stat)) stat = FIG_OK
   select case (trim(mode))
   case ('keep', 'follow')
      self%following = trim(mode)
   case default
      call figure_fail(FIG_ERR_ARGUMENT, "foresight_view%follow: '"//trim(mode)//"' is not 'keep' or 'follow'", stat)
   endselect
   endsubroutine fv_follow

   module subroutine fv_show(self, label, width, height, interactive, stat)
   class(foresight_view), intent(inout)         :: self        !< View.
   character(len=*),      intent(in)            :: label       !< The area's id (unique in the window, not shown).
   real(real64),          intent(in),  optional :: width       !< Width [pixels] (<= 0: the space left plus it).
   real(real64),          intent(in),  optional :: height      !< Height [pixels] (<= 0: the space left plus it).
   logical,               intent(in),  optional :: interactive !< Zoom, pan and readout (default the view's).
   integer(int32),        intent(out), optional :: stat        !< Status.
   type(script_object), allocatable             :: interp      !< The interpreter, out of the view while it draws.
   character(len=:), allocatable                :: iomsg       !< foresight's message.
   integer(int32)                               :: ios         !< foresight's status.
   logical                                      :: changed     !< The script ran again.
   real(real64)                                 :: now         !< The time [s].

   if (present(stat)) stat = FIG_OK
   if (.not. allocated(self%interp)) then
      call figure_fail(FIG_ERR_STATE, 'foresight_view%show: '//trim(label)//': no script (foresight_view%script)', stat)
      return
   endif
   changed = .false.
   now = figure_time()
   if (now - self%polled >= self%period) then
      self%polled = now
      if (.not. same_prints(self%prints, fingerprints(self))) then
         call rerun(self, ios, iomsg)
         if (ios /= 0_int32) then
            call figure_fail(FIG_ERR_FAILED, 'foresight_view%show: '//self%script_file//': '//iomsg, stat)
            return
         endif
         changed = .true.
      endif
   endif
   ! the figure is the interpreter's, a component of the view: moved out while the view draws it (two arguments of
   ! one call may not both be changed through the same object)
   call move_alloc(self%interp, interp)
   call self%draw(label, interp%figure, width=width, height=height, changed=changed, interactive=interactive, &
                  stat=stat)
   call move_alloc(interp, self%interp)
   endsubroutine fv_show

   subroutine run_script(self, ios, iomsg)
   !< The script run afresh (terminal `unknown` unless it sets one), its files' fingerprints kept.
   class(foresight_view),         intent(inout) :: self  !< View.
   integer(int32),                intent(out)   :: ios   !< foresight's status.
   character(len=:), allocatable, intent(out)   :: iomsg !< foresight's message.
   integer(I4P)                                 :: s     !< Status.

   if (.not. allocated(self%interp)) allocate(self%interp)
   call self%interp%init('')
   call self%interp%run_text('set terminal unknown', s, iomsg)
   if (s == 0_I4P) call self%interp%run_file(self%script_file, s, iomsg)
   ios = int(s, int32)
   if (.not. allocated(iomsg)) iomsg = ''
   self%runs = self%runs + 1_int32
   self%prints = fingerprints(self)
   self%polled = figure_time()
   self%valid = .false.
   endsubroutine run_script

   subroutine rerun(self, ios, iomsg)
   !< The script run again, its figure the new one; the axes the mouse changed carried over (their plot ranges, kept or
   !< following the data), and the 3-D views it turned; what the script sets elsewhere is the new run's.
   class(foresight_view),         intent(inout) :: self  !< View.
   integer(int32),                intent(out)   :: ios   !< foresight's status.
   character(len=:), allocatable, intent(out)   :: iomsg !< foresight's message.
   type(axis_home), allocatable                 :: zoom(:,:)  !< The ranges at the rerun (x, y, x2, y2; panel).
   type(axis_home), allocatable                 :: homes(:,:) !< The old run's own ranges.
   real(real64), allocatable                    :: views(:,:) !< The 3-D views at the rerun (rot_x, rot_z, scale).
   integer(int32)                               :: p, a  !< Panel, axis.
   logical                                      :: zoomed !< A zoom to carry over.
   logical                                      :: turned !< 3-D views to carry over.

   zoomed = self%zoomed .and. allocated(self%homes)
   turned = self%turned
   associate(fig => self%interp%figure)
      if (zoomed) then
         call move_alloc(self%homes, homes)
         allocate(zoom(4, size(fig%panels)))
         do p = 1_int32, size(fig%panels, kind=int32)
            zoom(1, p) = home_of(fig%panels(p)%xaxis)
            zoom(2, p) = home_of(fig%panels(p)%yaxis)
            zoom(3, p) = home_of(fig%panels(p)%x2axis)
            zoom(4, p) = home_of(fig%panels(p)%y2axis)
         enddo
      endif
      if (turned) then
         allocate(views(3, size(fig%panels)))
         do p = 1_int32, size(fig%panels, kind=int32)
            views(:, p) = real([fig%panels(p)%view3d%rot_x, fig%panels(p)%view3d%rot_z, fig%panels(p)%view3d%scale], &
                               real64)
         enddo
      endif
   endassociate
   self%zoomed = .false.
   self%turned = .false.
   call run_script(self, ios, iomsg)
   if (ios /= 0_int32) return
   associate(fig => self%interp%figure)
      if (.not. allocated(fig%panels)) return
      if (zoomed) then
         call save_homes(self, fig) ! the new run's own ranges, for a reset
         do p = 1_int32, min(size(fig%panels, kind=int32), size(zoom, 2, kind=int32), size(homes, 2, kind=int32))
            do a = 1_int32, 4_int32
               if (.not. moved_by_view(zoom(a, p), homes(a, p))) cycle
               select case (a)
               case (1_int32)
                  if (self%following == 'follow') then
                     call follow_x(fig%panels(p)%xaxis, zoom(a, p), last_x(fig, p))
                  else
                     call put_plot_range(fig%panels(p)%xaxis, zoom(a, p))
                  endif
               case (2_int32)
                  call put_plot_range(fig%panels(p)%yaxis, zoom(a, p))
               case (3_int32)
                  call put_plot_range(fig%panels(p)%x2axis, zoom(a, p))
               case default
                  call put_plot_range(fig%panels(p)%y2axis, zoom(a, p))
               endselect
            enddo
         enddo
      endif
      if (turned) then
         call save_views(self, fig) ! the new run's own views, for a reset
         do p = 1_int32, min(size(fig%panels, kind=int32), size(views, 2, kind=int32))
            fig%panels(p)%view3d%rot_x = real(views(1, p), R8P)
            fig%panels(p)%view3d%rot_z = real(views(2, p), R8P)
            fig%panels(p)%view3d%scale = real(views(3, p), R8P)
         enddo
      endif
   endassociate
   endsubroutine rerun

   subroutine follow_x(axis, zoom, xlast)
   !< The x axis zoomed as `zoom`, its range moved so that `xlast` is its largest value: its width (in the axis's space,
   !< log10 on a logarithmic axis) and direction kept (a reversed axis starts at `xlast`).
   type(axis_object), intent(inout) :: axis  !< Axis.
   type(axis_home),   intent(in)    :: zoom  !< Its zoomed ranges.
   real(real64),      intent(in)    :: xlast !< The newest abscissa.
   real(real64)                     :: f1, f2, fl, w !< The zoom's ends, the newest abscissa and the width, in the axis's
                                                     !< space.

   call put_plot_range(axis, zoom)
   if (.not. (xlast == xlast) .or. abs(xlast) > huge(1.0_real64)) return
   if (axis%log .and. xlast <= 0.0_real64) return
   f1 = forward(real(zoom%plot_min, R8P), axis%log)
   f2 = forward(real(zoom%plot_max, R8P), axis%log)
   fl = forward(real(xlast, R8P), axis%log)
   w = abs(f2 - f1)
   if (f2 >= f1) then
      call put_range(axis, fl - w, fl, axis%log)
   else
      call put_range(axis, fl, fl - w, axis%log)
   endif
   endsubroutine follow_x

   function last_x(fig, p) result(x)
   !< The largest finite abscissa of panel p's series (the newest row of a log); NaN for none.
   type(figure_object), intent(in) :: fig !< The figure.
   integer(int32),      intent(in) :: p   !< Panel.
   real(real64)                    :: x   !< Abscissa.
   integer(int32)                  :: k, i !< Series, point.

   x = -huge(1.0_real64)
   if (allocated(fig%panels(p)%series)) then
      do k = 1_int32, size(fig%panels(p)%series, kind=int32)
         if (.not. allocated(fig%panels(p)%series(k)%x)) cycle
         do i = 1_int32, size(fig%panels(p)%series(k)%x, kind=int32)
            associate(v => fig%panels(p)%series(k)%x(i))
               if (v == v .and. abs(v) <= huge(v)) x = max(x, real(v, real64))
            endassociate
         enddo
      enddo
   endif
   if (x == -huge(1.0_real64)) x = transfer(-1_int64, 1.0_real64) ! NaN: no abscissa
   endfunction last_x

   function fingerprints(self) result(prints)
   !< The fingerprints of the script and of the data files its last run read (size and content hash each).
   class(foresight_view), intent(in) :: self        !< View.
   integer(I8P), allocatable         :: prints(:,:) !< Fingerprints.
   integer(int32)                    :: n, f        !< Data files, file.

   n = 0_int32
   if (allocated(self%interp%data_files)) n = size(self%interp%data_files, kind=int32)
   allocate(prints(2, n + 1_int32))
   prints(:, 1) = file_fingerprint(self%script_file)
   do f = 1_int32, n
      prints(:, f + 1_int32) = file_fingerprint(self%interp%data_files(f)%text)
   enddo
   endfunction fingerprints

   pure function same_prints(a, b) result(same)
   !< Whether two lists of fingerprints are the same.
   integer(I8P), allocatable, intent(in) :: a(:,:) !< A list.
   integer(I8P),              intent(in) :: b(:,:) !< Another.
   logical                               :: same   !< The same.

   same = .false.
   if (.not. allocated(a)) return
   same = size(a, 2) == size(b, 2)
   if (same) same = all(a == b)
   endfunction same_prints

   ! the interaction

   subroutine interact(self, fig, moved)
   !< The area's event on the page drawn last: a double click restores the figure's ranges, the wheel zooms about the
   !< pointer, a left drag pans, a right drag's box sets the ranges; `moved` true when a range changed.
   class(foresight_view), intent(inout) :: self  !< View.
   type(figure_object),   intent(inout) :: fig   !< The figure.
   logical,               intent(inout) :: moved !< Ranges changed.
   integer(int32)                       :: k     !< The panel under the pointer (0: none).

   associate(ev => self%event)
      k = panel_at(self, ev%mouse)
      if (ev%double_clicked(1) .and. (k > 0_int32 .or. panel_at(self, ev%mouse, three_d=.true.) > 0_int32)) then
         if (self%zoomed) then
            call restore_homes(self, fig)
            moved = .true.
         endif
         if (self%turned) then
            call restore_views(self, fig)
            moved = .true.
         endif
         self%drag_panel = 0_int32
         self%turn_panel = 0_int32
         return
      endif
      call turn(self, fig, moved)
      if (ev%hovered .and. ev%wheel /= 0.0_real64 .and. k > 0_int32) then
         call zoom(self, fig, k, ev%mouse, ZOOM_STEP**ev%wheel, moved)
      endif
      if (ev%clicked(1)) self%drag_panel = k
      if (ev%down(1) .and. self%drag_panel > 0_int32 .and. any(ev%delta /= 0.0_real64)) then
         call pan(self, fig, self%drag_panel, ev%delta, moved)
      endif
      if (.not. ev%down(1)) self%drag_panel = 0_int32
      if (ev%clicked(2)) then
         self%box_panel = k
         self%box_from = ev%mouse
      endif
      if (ev%released(2) .and. self%box_panel > 0_int32) then
         if (all(abs(ev%mouse - self%box_from) > 3.0_real64)) call box(self, fig, self%box_panel, self%box_from, &
                                                                       ev%mouse, moved)
         self%box_panel = 0_int32
      endif
      if (.not. (ev%down(2) .or. ev%released(2))) self%box_panel = 0_int32
   endassociate
   endsubroutine interact

   function panel_at(self, m, three_d) result(k)
   !< The 2-D panel (with `three_d`, the 3-D one) of the page drawn last whose plot area holds the point `m` [area
   !< pixels]; 0 for none.
   class(foresight_view), intent(in)           :: self    !< View.
   real(real64),          intent(in)           :: m(2)    !< Point [area pixels].
   logical,               intent(in), optional :: three_d !< A 3-D panel (default false).
   integer(int32)                              :: k       !< Panel.
   integer(int32)                              :: j       !< Panel.
   logical                                     :: want3d  !< A 3-D panel looked for.

   k = 0_int32
   want3d = .false.
   if (present(three_d)) want3d = three_d
   do j = 1_int32, int(self%device%npanels, int32)
      associate(v => self%device%panels(j))
         if (v%three_d .neqv. want3d) cycle
         if (m(1) >= min(v%area(1), v%area(2)) .and. m(1) <= max(v%area(1), v%area(2)) .and. &
             m(2) >= min(v%area(3), v%area(4)) .and. m(2) <= max(v%area(3), v%area(4))) then
            k = j
            return
         endif
      endassociate
   enddo
   endfunction panel_at

   function figure_panel(self, fig, k) result(p)
   !< The figure's panel drawn as the device's k-th (a multiplot's panels without series are not drawn); 0 when the
   !< count differs from the device's (the panels changed since the page was drawn).
   class(foresight_view), intent(in) :: self !< View.
   type(figure_object),   intent(in) :: fig  !< The figure.
   integer(int32),        intent(in) :: k    !< The device's panel.
   integer(int32)                    :: p    !< The figure's.
   integer(int32)                    :: j, n !< Panel, panels drawn.

   p = 0_int32
   if (.not. allocated(fig%panels)) return
   n = 0_int32
   do j = 1_int32, size(fig%panels, kind=int32)
      if (size(fig%panels) > 1) then
         if (.not. allocated(fig%panels(j)%series)) cycle
      endif
      n = n + 1_int32
      if (n == k) p = j
   enddo
   if (n /= int(self%device%npanels, int32)) p = 0_int32
   endfunction figure_panel

   subroutine turn(self, fig, moved)
   !< A 3-D panel turned by a left drag (gnuplot's mouse rule from the angles at the press) or scaled by the wheel.
   class(foresight_view), intent(inout) :: self  !< View.
   type(figure_object),   intent(inout) :: fig   !< The figure.
   logical,               intent(inout) :: moved !< The view changed.
   integer(int32)                       :: k     !< The device's 3-D panel under the pointer.
   integer(int32)                       :: p     !< The figure's panel.
   real(real64)                         :: rx, rz !< New angles [deg].

   associate(ev => self%event)
      k = panel_at(self, ev%mouse, three_d=.true.)
      if (ev%clicked(1)) then
         self%turn_panel = 0_int32
         p = 0_int32
         if (k > 0_int32) p = figure_panel(self, fig, k)
         if (p > 0_int32) then
            if (.not. fig%panels(p)%view3d%map) then
               self%turn_panel = k
               self%turn_from = real([fig%panels(p)%view3d%rot_x, fig%panels(p)%view3d%rot_z], real64)
            endif
         endif
      endif
      if (ev%down(1) .and. self%turn_panel > 0_int32 .and. any(ev%delta /= 0.0_real64)) then
         p = figure_panel(self, fig, self%turn_panel)
         if (p > 0_int32) then
            call save_views(self, fig)
            call gnuplot_turn(self%turn_from, ev%drag, ev%size, rx, rz)
            call fig_view(fig, p, rx, rz)
            moved = .true.
         endif
      endif
      if (.not. ev%down(1)) self%turn_panel = 0_int32
      if (ev%hovered .and. ev%wheel /= 0.0_real64 .and. k > 0_int32) then
         p = figure_panel(self, fig, k)
         if (p > 0_int32) then
            if (.not. fig%panels(p)%view3d%map) then
               call save_views(self, fig)
               fig%panels(p)%view3d%scale = real(fig%panels(p)%view3d%scale / ZOOM_STEP**ev%wheel, R8P)
               moved = .true.
            endif
         endif
      endif
   endassociate
   endsubroutine turn

   pure subroutine gnuplot_turn(from, drag, size, rx, rz)
   !< gnuplot's rotation by the mouse (mouse.c, a drag with button 1): from the angles at the press, rot_x by 180
   !< degrees a height of the plot dragged down, rot_z by 360 a width dragged right; rounded to whole degrees, rot_x
   !< modulo 360 then within 0 to 180, rot_z modulo 360.
   real(real64), intent(in)  :: from(2) !< rot_x, rot_z at the press [deg].
   real(real64), intent(in)  :: drag(2) !< The pointer from the press [pixels, y down].
   real(real64), intent(in)  :: size(2) !< The plot's width and height [pixels].
   real(real64), intent(out) :: rx, rz  !< New angles [deg].

   rx = floor(0.5_real64 + mod(from(1) + 180.0_real64 * drag(2) / size(2), 360.0_real64))
   if (rx < 0.0_real64) rx = rx + 360.0_real64
   if (rx > 180.0_real64) rx = 180.0_real64
   rz = floor(0.5_real64 + mod(from(2) + 360.0_real64 * drag(1) / size(1), 360.0_real64))
   if (rz < 0.0_real64) rz = rz + 360.0_real64
   endsubroutine gnuplot_turn

   subroutine fig_view(fig, p, rx, rz)
   !< Panel p's view at the angles (`set view rx, rz`).
   type(figure_object), intent(inout) :: fig    !< The figure.
   integer(int32),      intent(in)    :: p      !< Panel.
   real(real64),        intent(in)    :: rx, rz !< Angles [deg].
   integer(int32)                     :: current !< The figure's current panel.

   current = int(fig%current, int32)
   fig%current = int(p, I4P)
   call fig%set_view(rot_x=real(rx, R8P), rot_z=real(rz, R8P))
   fig%current = int(current, I4P)
   endsubroutine fig_view

   subroutine save_views(self, fig)
   !< The figure's own 3-D views kept, before the view's first turn.
   class(foresight_view), intent(inout) :: self !< View.
   type(figure_object),   intent(in)    :: fig  !< The figure.
   integer(int32)                       :: p    !< Panel.

   if (self%turned) return
   if (allocated(self%views)) deallocate(self%views)
   allocate(self%views(4, size(fig%panels)))
   do p = 1_int32, size(fig%panels, kind=int32)
      self%views(:, p) = real([fig%panels(p)%view3d%rot_x, fig%panels(p)%view3d%rot_z, fig%panels(p)%view3d%scale, &
                               real(fig%panels(p)%view3d%projection, R8P)], real64)
   enddo
   self%turned = .true.
   endsubroutine save_views

   subroutine restore_views(self, fig)
   !< The figure's own 3-D views back.
   class(foresight_view), intent(inout) :: self !< View.
   type(figure_object),   intent(inout) :: fig  !< The figure.
   integer(int32)                       :: p    !< Panel.

   if (.not. allocated(self%views)) return
   do p = 1_int32, min(size(fig%panels, kind=int32), size(self%views, 2, kind=int32))
      fig%panels(p)%view3d%rot_x = real(self%views(1, p), R8P)
      fig%panels(p)%view3d%rot_z = real(self%views(2, p), R8P)
      fig%panels(p)%view3d%scale = real(self%views(3, p), R8P)
      fig%panels(p)%view3d%projection = nint(self%views(4, p), I4P)
   enddo
   self%turned = .false.
   endsubroutine restore_views

   subroutine zoom(self, fig, k, m, s, moved)
   !< Panel k's ranges multiplied by `s` about the point `m` [area pixels]: the value under it stays.
   class(foresight_view), intent(inout) :: self  !< View.
   type(figure_object),   intent(inout) :: fig   !< The figure.
   integer(int32),        intent(in)    :: k     !< The device's panel.
   real(real64),          intent(in)    :: m(2)  !< Pointer [area pixels].
   real(real64),          intent(in)    :: s     !< Factor.
   logical,               intent(inout) :: moved !< Ranges changed.
   integer(int32)                       :: p     !< The figure's panel.
   real(real64)                         :: tx, ty !< The pointer along x and y [fractions from their start].

   p = figure_panel(self, fig, k)
   if (p == 0_int32) return
   call save_homes(self, fig)
   associate(v => self%device%panels(k), panel => fig%panels(p))
      tx = (m(1) - v%area(1)) / (v%area(2) - v%area(1))
      ty = (v%area(4) - m(2)) / (v%area(4) - v%area(3))
      call scale_axis(panel%xaxis, v%x, v%xlog, tx, s)
      call scale_axis(panel%yaxis, v%y, v%ylog, ty, s)
      if (v%x2_active) call scale_axis(panel%x2axis, v%x2, v%x2log, tx, s)
      if (v%y2_active) call scale_axis(panel%y2axis, v%y2, v%y2log, ty, s)
   endassociate
   moved = .true.
   endsubroutine zoom

   subroutine pan(self, fig, k, d, moved)
   !< Panel k's ranges moved by `d` [pixels]: the data follow the pointer.
   class(foresight_view), intent(inout) :: self  !< View.
   type(figure_object),   intent(inout) :: fig   !< The figure.
   integer(int32),        intent(in)    :: k     !< The device's panel.
   real(real64),          intent(in)    :: d(2)  !< The pointer's motion [pixels].
   logical,               intent(inout) :: moved !< Ranges changed.
   integer(int32)                       :: p     !< The figure's panel.
   real(real64)                         :: fx, fy !< The motion along x and y [fractions of the axes].

   p = figure_panel(self, fig, k)
   if (p == 0_int32) return
   call save_homes(self, fig)
   associate(v => self%device%panels(k), panel => fig%panels(p))
      fx = -d(1) / (v%area(2) - v%area(1))
      fy = d(2) / (v%area(4) - v%area(3))
      call shift_axis(panel%xaxis, v%x, v%xlog, fx)
      call shift_axis(panel%yaxis, v%y, v%ylog, fy)
      if (v%x2_active) call shift_axis(panel%x2axis, v%x2, v%x2log, fx)
      if (v%y2_active) call shift_axis(panel%y2axis, v%y2, v%y2log, fy)
   endassociate
   moved = .true.
   endsubroutine pan

   subroutine box(self, fig, k, a, b, moved)
   !< Panel k's ranges those of the box of corners `a` and `b` [area pixels] (an axis keeps its direction).
   class(foresight_view), intent(inout) :: self  !< View.
   type(figure_object),   intent(inout) :: fig   !< The figure.
   integer(int32),        intent(in)    :: k     !< The device's panel.
   real(real64),          intent(in)    :: a(2)  !< A corner [area pixels].
   real(real64),          intent(in)    :: b(2)  !< The opposite one.
   logical,               intent(inout) :: moved !< Ranges changed.
   integer(int32)                       :: p     !< The figure's panel.
   real(real64)                         :: tx(2), ty(2) !< The corners along x and y [fractions from their start].

   p = figure_panel(self, fig, k)
   if (p == 0_int32) return
   call save_homes(self, fig)
   associate(v => self%device%panels(k), panel => fig%panels(p))
      tx = ([a(1), b(1)] - v%area(1)) / (v%area(2) - v%area(1))
      ty = (v%area(4) - [a(2), b(2)]) / (v%area(4) - v%area(3))
      call clip_axis(panel%xaxis, v%x, v%xlog, minval(tx), maxval(tx))
      call clip_axis(panel%yaxis, v%y, v%ylog, minval(ty), maxval(ty))
      if (v%x2_active) call clip_axis(panel%x2axis, v%x2, v%x2log, minval(tx), maxval(tx))
      if (v%y2_active) call clip_axis(panel%y2axis, v%y2, v%y2log, minval(ty), maxval(ty))
   endassociate
   moved = .true.
   endsubroutine box

   pure function forward(v, logscale) result(f)
   !< A value in its axis's space: itself, or its log10 on a logarithmic axis.
   real(R8P), intent(in) :: v        !< Value.
   logical,   intent(in) :: logscale !< Logarithmic axis.
   real(real64)          :: f        !< In the axis's space.

   f = real(v, real64)
   if (logscale) f = log10(max(real(v, real64), tiny(1.0_real64)))
   endfunction forward

   pure function backward(f, logscale) result(v)
   !< A value from its axis's space.
   real(real64), intent(in) :: f        !< In the axis's space.
   logical,      intent(in) :: logscale !< Logarithmic axis.
   real(R8P)                :: v        !< Value.

   v = real(f, R8P)
   if (logscale) v = real(10.0_real64**f, R8P)
   endfunction backward

   subroutine scale_axis(axis, r, logscale, t, s)
   !< The axis's range, `r` at its start and end, multiplied by `s` about the fraction t of it.
   type(axis_object), intent(inout) :: axis     !< Axis.
   real(R8P),         intent(in)    :: r(2)     !< Its values at its start and end, as drawn.
   logical,           intent(in)    :: logscale !< Logarithmic.
   real(real64),      intent(in)    :: t        !< The fixed point [fraction from the start].
   real(real64),      intent(in)    :: s        !< Factor.
   real(real64)                     :: f1, f2, c !< Ends and the fixed point in the axis's space.

   f1 = forward(r(1), logscale)
   f2 = forward(r(2), logscale)
   c = f1 + t * (f2 - f1)
   call put_range(axis, c + (f1 - c) * s, c + (f2 - c) * s, logscale)
   endsubroutine scale_axis

   subroutine shift_axis(axis, r, logscale, f)
   !< The axis's range, `r` at its start and end, moved by the fraction f of it.
   type(axis_object), intent(inout) :: axis     !< Axis.
   real(R8P),         intent(in)    :: r(2)     !< Its values at its start and end, as drawn.
   logical,           intent(in)    :: logscale !< Logarithmic.
   real(real64),      intent(in)    :: f        !< Motion [fraction of the axis].
   real(real64)                     :: f1, f2   !< Ends in the axis's space.

   f1 = forward(r(1), logscale)
   f2 = forward(r(2), logscale)
   call put_range(axis, f1 + f * (f2 - f1), f2 + f * (f2 - f1), logscale)
   endsubroutine shift_axis

   subroutine clip_axis(axis, r, logscale, t0, t1)
   !< The axis's range, `r` at its start and end, cut to the fractions t0 to t1 of it.
   type(axis_object), intent(inout) :: axis     !< Axis.
   real(R8P),         intent(in)    :: r(2)     !< Its values at its start and end, as drawn.
   logical,           intent(in)    :: logscale !< Logarithmic.
   real(real64),      intent(in)    :: t0, t1   !< The new start and end [fractions from the start].
   real(real64)                     :: f1, f2   !< Ends in the axis's space.

   f1 = forward(r(1), logscale)
   f2 = forward(r(2), logscale)
   call put_range(axis, f1 + t0 * (f2 - f1), f1 + t1 * (f2 - f1), logscale)
   endsubroutine clip_axis

   subroutine put_range(axis, f1, f2, logscale)
   !< The axis's plot range from its ends in the axis's space, when foresight can lay it out: finite, its ends apart by
   !< more than 1e-12 of their size (foresight stops on an empty range), within 1e-100 to 1e100 on a logarithmic axis
   !< (foresight stops on a range not positive) and 1e100 in size on a linear one (beyond, foresight's ticks overflow:
   !< its minor ticks of a log range of hundreds of decades raise an invalid operation); else the axis is left as it
   !< is (a zoom or a pan stops there).
   type(axis_object), intent(inout) :: axis     !< Axis.
   real(real64),      intent(in)    :: f1, f2   !< Its start and end in the axis's space.
   logical,           intent(in)    :: logscale !< Logarithmic.
   real(real64)                     :: big      !< The ends' size.

   if (.not. (f1 == f1 .and. f2 == f2)) return
   if (logscale) then
      if (max(abs(f1), abs(f2)) > 100.0_real64) return
   else
      if (max(abs(f1), abs(f2)) > 1.0e100_real64) return
   endif
   big = max(abs(f1), abs(f2), 1.0e-290_real64)
   if (abs(f2 - f1) <= 1.0e-12_real64 * big) return
   call set_plot_range(axis, backward(f1, logscale), backward(f2, logscale))
   endsubroutine put_range

   pure subroutine set_plot_range(axis, a, b)
   !< The axis's plot range: `a` at its start, `b` at its end (gnuplot's `plot [a:b]`).
   type(axis_object), intent(inout) :: axis !< Axis.
   real(R8P),         intent(in)    :: a    !< Value at the start.
   real(R8P),         intent(in)    :: b    !< Value at the end.

   axis%plot_min_fixed = .true.
   axis%plot_min = a
   axis%plot_max_fixed = .true.
   axis%plot_max = b
   endsubroutine set_plot_range

   subroutine save_homes(self, fig)
   !< The figure's own ranges kept, before the view's first change.
   class(foresight_view), intent(inout) :: self !< View.
   type(figure_object),   intent(in)    :: fig  !< The figure.
   integer(int32)                       :: p    !< Panel.

   if (self%zoomed) return
   if (allocated(self%homes)) deallocate(self%homes)
   allocate(self%homes(4, size(fig%panels)))
   do p = 1_int32, size(fig%panels, kind=int32)
      self%homes(1, p) = home_of(fig%panels(p)%xaxis)
      self%homes(2, p) = home_of(fig%panels(p)%yaxis)
      self%homes(3, p) = home_of(fig%panels(p)%x2axis)
      self%homes(4, p) = home_of(fig%panels(p)%y2axis)
   enddo
   self%zoomed = .true.
   endsubroutine save_homes

   subroutine restore_homes(self, fig)
   !< The figure's own ranges back.
   class(foresight_view), intent(inout) :: self !< View.
   type(figure_object),   intent(inout) :: fig  !< The figure.
   integer(int32)                       :: p    !< Panel.

   if (.not. allocated(self%homes)) return
   do p = 1_int32, min(size(fig%panels, kind=int32), size(self%homes, 2, kind=int32))
      call put_home(fig%panels(p)%xaxis, self%homes(1, p))
      call put_home(fig%panels(p)%yaxis, self%homes(2, p))
      call put_home(fig%panels(p)%x2axis, self%homes(3, p))
      call put_home(fig%panels(p)%y2axis, self%homes(4, p))
   enddo
   self%zoomed = .false.
   endsubroutine restore_homes

   pure function home_of(axis) result(home)
   !< An axis's ranges.
   type(axis_object), intent(in) :: axis !< Axis.
   type(axis_home)               :: home !< Its ranges.

   home%min_fixed = axis%min_fixed
   home%max_fixed = axis%max_fixed
   home%min_user = real(axis%min_user, real64)
   home%max_user = real(axis%max_user, real64)
   home%plot_min_fixed = axis%plot_min_fixed
   home%plot_max_fixed = axis%plot_max_fixed
   home%plot_min = real(axis%plot_min, real64)
   home%plot_max = real(axis%plot_max, real64)
   endfunction home_of

   pure function moved_by_view(now, home) result(moved)
   !< Whether an axis's plot range is the view's (not its figure's own).
   type(axis_home), intent(in) :: now  !< The axis's ranges now.
   type(axis_home), intent(in) :: home !< Its figure's own.
   logical                     :: moved !< Changed by the view.

   moved = (now%plot_min_fixed .neqv. home%plot_min_fixed) .or. (now%plot_max_fixed .neqv. home%plot_max_fixed) .or. &
           now%plot_min /= home%plot_min .or. now%plot_max /= home%plot_max
   endfunction moved_by_view

   pure subroutine put_plot_range(axis, home)
   !< An axis's plot range set as in `home` (its user range left as it is).
   type(axis_object), intent(inout) :: axis !< Axis.
   type(axis_home),   intent(in)    :: home !< Ranges.

   axis%plot_min_fixed = home%plot_min_fixed
   axis%plot_max_fixed = home%plot_max_fixed
   axis%plot_min = real(home%plot_min, R8P)
   axis%plot_max = real(home%plot_max, R8P)
   endsubroutine put_plot_range

   pure subroutine put_home(axis, home)
   !< An axis's ranges set back.
   type(axis_object), intent(inout) :: axis !< Axis.
   type(axis_home),   intent(in)    :: home !< Its ranges.

   axis%min_fixed = home%min_fixed
   axis%max_fixed = home%max_fixed
   axis%min_user = real(home%min_user, R8P)
   axis%max_user = real(home%max_user, R8P)
   axis%plot_min_fixed = home%plot_min_fixed
   axis%plot_max_fixed = home%plot_max_fixed
   axis%plot_min = real(home%plot_min, R8P)
   axis%plot_max = real(home%plot_max, R8P)
   endsubroutine put_home

   function from_picture(self) result(drawn)
   !< The page kept drawn from its picture (#17 2.6). When the picture is not the page on the tape, or the area moved by
   !< a fraction of a pixel, the picture is drawn instead: the tape replayed on the core's offscreen list, over the box
   !< of whole pixels around the area, drawn by the CPU renderer at the framebuffer's scale as that part of the
   !< display's picture (its `view` and `offset`), cleared to the page's
   !< background, and uploaded into the view's texture; the frame that does it draws the page from the tape (`.false.`),
   !< as a texture made on a frame shows from the next one in headless and remote modes. `.false.` too (nothing drawn)
   !< when the view does not keep pictures, the page has no opaque background or holds images, or the box is empty or
   !< too large for a texture.
   class(foresight_view), intent(inout) :: self    !< View.
   logical                              :: drawn   !< The page is drawn.
   real(real64)                         :: o(2)    !< The area's top left [pixels].
   real(R8P)                            :: at(2)   !< ... as the device takes it.
   real(real64)                         :: box(4)  !< The box of whole pixels around the area: left, top, right, bottom.
   real(real64)                         :: frac(2) !< The area's top left past the box's [pixels].
   real(real64)                         :: sx, sy  !< Framebuffer pixels a pixel.
   real(real64)                         :: t0      !< Clock at the picture's start [s].
   real(c_float)                        :: clear(3) !< The page's background, RGB in [0, 1].
   integer(int32)                       :: pw, ph  !< The picture's size [framebuffer pixels].
   integer(int32)                       :: i, j, k !< Column, row, byte.
   integer(int32)                       :: s       !< Status.
   type(im_texture_ref)                 :: ref     !< The picture's texture.

   drawn = .false.
   if (.not. self%as_picture .or. .not. self%device%opaque .or. self%device%tape%ntex > 0_int32 .or. &
       self%device%tape%nop == 0_int32) return
   o = self%event%origin
   box = [real(floor(o(1)), real64), real(floor(o(2)), real64), real(ceiling(o(1) + self%laid(1)), real64), &
          real(ceiling(o(2) + self%laid(2)), real64)]
   frac = o - box(1:2)
   if (.not. self%picture_valid .or. any(abs(frac - self%picture_frac) > 1.0e-6_real64)) then
      call core_framebuffer_scale(sx, sy)
      pw = nint((box(3) - box(1)) * sx, int32)
      ph = nint((box(4) - box(2)) * sy, int32)
      if (pw <= 0_int32 .or. ph <= 0_int32 .or. pw > 8192_int32 .or. ph > 8192_int32) return
      t0 = figure_time()
      call core_offscreen_begin(box(1), box(2), box(3), box(4))
      self%device%layer = CORE_LAYER_OFFSCREEN
      at = real(o, R8P)
      call self%device%replay(at)
      self%device%layer = CORE_LAYER_WINDOW
      call core_offscreen_frame(offscreen)
      painter%view = nint(offscreen%size * offscreen%fb_scale, int32) ! the display's picture, of which ...
      painter%offset = nint(box(1:2) * [sx, sy], int32)                 ! ... the box's part, to the bit
      if (allocated(rgb)) then
         if (size(rgb) < 3 * pw * ph) deallocate(rgb)
      endif
      if (.not. allocated(rgb)) allocate(rgb(3 * pw * ph))
      if (allocated(rgba)) then
         if (size(rgba, 2) /= pw .or. size(rgba, 3) /= ph) deallocate(rgba)
      endif
      if (.not. allocated(rgba)) allocate(rgba(4, pw, ph))
      associate(c => self%device%backdrop)
         clear = [real(iand(c, 255_int32), c_float), real(ibits(c, 8, 8), c_float), real(ibits(c, 16, 8), c_float)] / &
                 255.0_c_float
      endassociate
      call painter%render(offscreen, pw, ph, clear, rgb)
      k = 0_int32
      do j = 1_int32, ph
         do i = 1_int32, pw
            rgba(1:3, i, j) = rgb(k + 1_int32:k + 3_int32)
            rgba(4, i, j) = -1_int8
            k = k + 3_int32
         enddo
      enddo
      if (self%picture%is_initialized()) then
         if (self%picture%width() /= pw .or. self%picture%height() /= ph) call self%picture%destroy()
      endif
      if (.not. self%picture%is_initialized()) then
         call self%picture%init(pw, ph, stat=s)
         if (s /= FIG_OK) return
      endif
      call self%picture%update(rgba, stat=s)
      if (s /= FIG_OK) return
      self%picture_valid = .true.
      self%picture_frac = frac
      self%pictures = self%pictures + 1_int32
      self%picture_seconds = figure_time() - t0
      return ! a texture made on a frame shows from the next one (headless and remote modes): this frame the tape's
   endif
   call core_draw_begin(CORE_LAYER_WINDOW)
   call core_texture_sampling(.true.) ! the texture's own filter: nearest, a texel a pixel
   ref = texture_ref(self%picture)
   call core_draw_image(int(ref%TexID, int64), box(1), box(2), box(3), box(4))
   call core_texture_sampling(.false.)
   call core_draw_end()
   drawn = .true.
   endfunction from_picture

   subroutine overlay(self)
   !< Over the figure, this frame: the box a right drag draws, and the data coordinates under the pointer at the plot
   !< area's top left (x and y; x2, y2 when drawn).
   class(foresight_view), intent(in) :: self  !< View.
   character(len=:), allocatable     :: text  !< The readout.
   real(real64)                      :: o(2)  !< The area's top left on the screen [pixels].
   real(real64)                      :: tx, ty !< The pointer along x and y [fractions from their start].
   real(real64)                      :: tw, th !< The readout's size [pixels].
   integer(int32)                    :: k     !< The panel under the pointer.

   associate(ev => self%event)
      o = ev%origin
      if (self%box_panel > 0_int32 .and. ev%down(2)) then
         call ig_draw_rect(o(1) + self%box_from(1), o(2) + self%box_from(2), o(1) + ev%mouse(1), o(2) + ev%mouse(2), &
                           [0.25_real64, 0.45_real64, 0.95_real64, 0.15_real64], filled=.true.)
         call ig_draw_rect(o(1) + self%box_from(1), o(2) + self%box_from(2), o(1) + ev%mouse(1), o(2) + ev%mouse(2), &
                           [0.25_real64, 0.45_real64, 0.95_real64, 0.9_real64])
      endif
      if (.not. ev%hovered) return
      k = panel_at(self, ev%mouse)
      if (k == 0_int32) return
      associate(v => self%device%panels(k))
         tx = (ev%mouse(1) - v%area(1)) / (v%area(2) - v%area(1))
         ty = (v%area(4) - ev%mouse(2)) / (v%area(4) - v%area(3))
         text = 'x '//value_text(v%x, v%xlog, tx)//'   y '//value_text(v%y, v%ylog, ty)
         if (v%x2_active) text = text//'   x2 '//value_text(v%x2, v%x2log, tx)
         if (v%y2_active) text = text//'   y2 '//value_text(v%y2, v%y2log, ty)
         call core_text_size(text, tw, th)
         call ig_draw_rect(o(1) + v%area(1) + 2.0_real64, o(2) + v%area(3) + 2.0_real64,                 &
                           o(1) + v%area(1) + tw + 10.0_real64, o(2) + v%area(3) + th + 6.0_real64,       &
                           [1.0_real64, 1.0_real64, 1.0_real64, 0.85_real64], filled=.true.)
         call ig_draw_text(o(1) + v%area(1) + 6.0_real64, o(2) + v%area(3) + 4.0_real64, text,          &
                           [0.1_real64, 0.1_real64, 0.1_real64, 1.0_real64])
      endassociate
   endassociate
   endsubroutine overlay

   function value_text(r, logscale, t) result(text)
   !< The value at the fraction t of an axis, `r` at its start and end, as C's `%.5g`.
   real(R8P),    intent(in)      :: r(2)     !< The axis's values at its start and end.
   logical,      intent(in)      :: logscale !< Logarithmic.
   real(real64), intent(in)      :: t        !< Fraction from the start.
   character(len=:), allocatable :: text     !< The value.
   real(real64)                  :: f1, f2   !< Ends in the axis's space.

   f1 = forward(r(1), logscale)
   f2 = forward(r(2), logscale)
   text = c_real('', 0_I4P, 5_I4P, 'g', backward(f1 + t * (f2 - f1), logscale))
   endfunction value_text
endsubmodule figure_foresight_impl
