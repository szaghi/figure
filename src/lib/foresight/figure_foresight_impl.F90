!< figure_foresight_impl, the procedures of figure_foresight.
submodule (figure_foresight) figure_foresight_impl
!< figure_foresight_impl, the procedures of figure_foresight.
!<
!< The views of `ig_foresight` are kept here, by the id of their label in the window's id stack (figure_core's
!< `core_get_id`), for the program's life (as Dear ImGui keeps a window's state).
use figure_base, only : figure_fail, figure_time
use figure_canvas, only : ig_canvas
use figure_core, only : core_get_id
use figure_status, only : FIG_ERR_FAILED, FIG_OK
use penf, only : R8P

implicit none

type(foresight_view), allocatable, target, save :: views(:)          !< `ig_foresight`'s views.
integer(int32),       allocatable,         save :: keys(:)           !< Their labels' ids.
integer(int32),                            save :: nviews = 0_int32  !< Views kept.

contains
   module subroutine fv_draw(self, label, fig, width, height, changed, stat)
   class(foresight_view), intent(inout)         :: self    !< View.
   character(len=*),      intent(in)            :: label   !< The area's id (unique in the window, not shown).
   type(figure_object),   intent(inout)         :: fig     !< The figure.
   real(real64),          intent(in),  optional :: width   !< Width [pixels] (<= 0: the space left plus it).
   real(real64),          intent(in),  optional :: height  !< Height [pixels] (<= 0: the space left plus it).
   logical,               intent(in),  optional :: changed !< The figure changed since the last frame.
   integer(int32),        intent(out), optional :: stat    !< Status.
   character(len=:), allocatable                :: iomsg   !< foresight's message.
   real(real64)                                 :: w, h    !< The area's size asked [pixels].
   real(R8P)                                    :: page(2) !< The figure's own page size [pixels].
   real(real64)                                 :: t0      !< Clock at the layout's start [s].
   integer(int32)                               :: s       !< Status.
   integer(int32)                               :: ios     !< foresight's status.
   logical                                      :: again   !< Lay out again.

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
   if (.not. again) then
      call self%device%replay(real(self%event%origin, R8P))
      return
   endif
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
   if (ios /= 0) then
      if (.not. allocated(iomsg)) iomsg = 'the figure was not drawn'
      call figure_fail(FIG_ERR_FAILED, 'ig_foresight: '//trim(label)//': '//iomsg, stat)
   endif
   endsubroutine fv_draw

   module subroutine fv_invalidate(self)
   class(foresight_view), intent(inout) :: self !< View.

   self%valid = .false.
   endsubroutine fv_invalidate

   module subroutine fv_release(self)
   class(foresight_view), intent(inout) :: self !< View.

   call self%device%release()
   self%valid = .false.
   self%laid = -1.0_real64
   endsubroutine fv_release

   module subroutine ig_foresight(label, fig, width, height, changed, stat)
   character(len=*),    intent(in)            :: label   !< The area's id (unique in the window, not shown).
   type(figure_object), intent(inout)         :: fig     !< The figure.
   real(real64),        intent(in),  optional :: width   !< Width [pixels] (<= 0: the space left plus it).
   real(real64),        intent(in),  optional :: height  !< Height [pixels] (<= 0: the space left plus it).
   logical,             intent(in),  optional :: changed !< The figure changed since the last frame.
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
   call views(k)%draw(label, fig, width=width, height=height, changed=changed, stat=stat)
   endsubroutine ig_foresight
endsubmodule figure_foresight_impl
