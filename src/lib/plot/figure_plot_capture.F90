!< figure_plot_capture, a plot's items, axes and texts copied on the frame a save asks for (szaghi/figure#17 3.1).
module figure_plot_capture
!< figure_plot_capture, a plot's items, axes and texts copied on the frame a save asks for (szaghi/figure#17 3.1).
!<
!< szaghi/figure#17 D5 (option A): `ip_*` plots are immediate mode, their data exist only during the frame that draws
!< them. A save of a plot is a request (`cap_request`: the plot's title, the file): the next time a plot of that title is
!< begun (figure_plot_frame's `pf_begin_plot`), the capture opens; each item shown on it (figure_plot_items, after the
!< frame's `pf_item_begin`) copies its series, undecimated, with its resolved style; at the plot's end (`pf_end_plot`)
!< the axes as drawn on that frame (ranges, scales, labels, inversion, sides), the title, the legend's place, the
!< annotations and the tags are added and the capture is handed to the writer (`cap_set_writer`: figure_app installs
!< figure_foresight_export's, which lays it out as a foresight figure). Hidden items are not shown, hence not copied.
!<
!< Nothing here knows foresight: the module names FIGURE's types only, so `use figure` reads no foresight module file
!< (#17 D6). The items check `cap_on` once per item, not per point; nothing is copied on other frames.
!<
!< An item kind the items do not copy stays `CAP_NONE` with its label and style: the writer lists it as not saved.
use, intrinsic :: iso_fortran_env, only : int32, int64, real64

implicit none
private
public :: capture_item, capture_axis, plot_capture, capture_writer, capture_notifier
public :: cap_on, cap_request, cap_cancel, cap_pending, cap_open, cap_close, cap_result, cap_set_writer, cap_writer_set
public :: cap_item_begin, cap_item_style, cap_item_data, cap_item_labels, cap_annotation, cap_take, cap_reset
public :: cap_last_is, cap_menu_save, cap_set_notifier
public :: CAP_NONE, CAP_LINE, CAP_SCATTER, CAP_STAIRS, CAP_STEMS, CAP_SHADED, CAP_BARS, CAP_ERROR_BARS
public :: CAP_INF_LINES, CAP_PIE, CAP_BUBBLES, CAP_DIGITAL, CAP_TEXT, CAP_HEATMAP, CAP_IMAGE, CAP_KIND_NAMES
public :: CAP_SCALE_LINEAR, CAP_SCALE_TIME, CAP_SCALE_LOG, CAP_SCALE_SYMLOG
public :: CAP_IDLE, CAP_WAITING, CAP_DONE, CAP_FAILED

! item kinds
integer(int32), parameter :: CAP_NONE = 0_int32        !< Not copied (an item the items do not copy).
integer(int32), parameter :: CAP_LINE = 1_int32        !< `ip_line`: x, y.
integer(int32), parameter :: CAP_SCATTER = 2_int32     !< `ip_scatter`: x, y.
integer(int32), parameter :: CAP_STAIRS = 3_int32      !< `ip_stairs`: x, y.
integer(int32), parameter :: CAP_STEMS = 4_int32       !< `ip_stems`: x, y; `ref` the base.
integer(int32), parameter :: CAP_SHADED = 5_int32      !< `ip_shaded`: x, y (one curve), y2 (the other).
integer(int32), parameter :: CAP_BARS = 6_int32        !< Bars (`ip_bars`, `ip_bar_groups`, `ip_histogram`): each the
                                                       !< rectangle (x(i) - w/2, y2(i))-(x(i) + w/2, y(i)), w = `size`;
                                                       !< horizontal: (y2(i), x(i) - w/2)-(y(i), x(i) + w/2).
integer(int32), parameter :: CAP_ERROR_BARS = 7_int32  !< `ip_error_bars`: x, y, bars from y - e1 to y + e2 (x with
                                                       !< `horizontal`).
integer(int32), parameter :: CAP_INF_LINES = 8_int32   !< `ip_inf_lines`: x the positions (y with `horizontal`).
integer(int32), parameter :: CAP_PIE = 9_int32         !< A slice of `ip_pie_chart` (an item each): centre x(1), y(1),
                                                       !< radius e1(1), from `bounds(1)` to `bounds(2)` [degrees,
                                                       !< counterclockwise from x], the value `bounds(3)`.
integer(int32), parameter :: CAP_BUBBLES = 10_int32    !< `ip_bubbles`: x, y, e1 the radii [plot units].
integer(int32), parameter :: CAP_DIGITAL = 11_int32    !< `ip_digital`: x, y.
integer(int32), parameter :: CAP_TEXT = 12_int32       !< A text at x(1), y(1) (`ip_text`, `ip_annotation`): `text`,
                                                       !< `horizontal` false: written bottom to top.
integer(int32), parameter :: CAP_HEATMAP = 13_int32    !< `ip_heatmap`, `ip_histogram2d`, `ip_field_image`: z(col,
                                                       !< row) over `bounds` (x min, x max, y min, y max), row 1 at y
                                                       !< min; the scale `scale`; the colormap `cmap`.
integer(int32), parameter :: CAP_IMAGE = 14_int32      !< `ip_image`: a texture (`bounds`), not copied.
character(len=12), parameter :: CAP_KIND_NAMES(0:14) = [character(len=12) :: 'none', 'line', 'scatter', 'stairs', &
   'stems', 'shaded', 'bars', 'error bars', 'inf lines', 'pie chart', 'bubbles', 'digital', 'text', 'heatmap', 'image']
! axis scales (ImPlotScale)
integer(int32), parameter :: CAP_SCALE_LINEAR = 0_int32 !< Linear.
integer(int32), parameter :: CAP_SCALE_TIME = 1_int32   !< Time (UTC seconds).
integer(int32), parameter :: CAP_SCALE_LOG = 2_int32    !< Log10.
integer(int32), parameter :: CAP_SCALE_SYMLOG = 3_int32 !< Symmetric log.
! the request's states
integer(int32), parameter :: CAP_IDLE = 0_int32    !< No request, or its outcome taken.
integer(int32), parameter :: CAP_WAITING = 1_int32 !< Asked, the plot not drawn yet.
integer(int32), parameter :: CAP_DONE = 2_int32    !< Written (or kept).
integer(int32), parameter :: CAP_FAILED = 3_int32  !< Failed (`message`).
integer(int32), parameter :: CAP_FRAMES = 2_int32  !< Frames after the request's within which the plot must be drawn.

type :: capture_item
   !< An item as its frame drew it: the kind, the series undecimated, the style resolved (automatic colours given).
   integer(int32)                :: kind = CAP_NONE       !< Kind (`CAP_*`).
   character(len=:), allocatable :: label                 !< Legend label ('' or '##...': none).
   logical                       :: in_legend = .true.    !< Listed in the legend (not `NoLegend`, not '##').
   integer(int32)                :: x_axis = 1_int32      !< Its x axis, 1 to 3 (X1 to X3).
   integer(int32)                :: y_axis = 1_int32      !< Its y axis, 1 to 3 (Y1 to Y3).
   real(real64)                  :: line(4) = 0.0_real64  !< Line colour, RGBA in [0, 1] (the style's alpha applied).
   real(real64)                  :: fill(4) = 0.0_real64  !< Fill colour.
   real(real64)                  :: mline(4) = 0.0_real64 !< Markers' outline colour.
   real(real64)                  :: mfill(4) = 0.0_real64 !< Markers' fill colour.
   real(real64)                  :: weight = 1.0_real64   !< Line weight [pixels].
   integer(int32)                :: marker = -2_int32     !< Marker (ImPlotMarker; < 0 none).
   real(real64)                  :: marker_size = 4.0_real64 !< Marker radius [pixels].
   real(real64)                  :: size = 4.0_real64     !< Whiskers' width [pixels], bars' width [plot units].
   integer(int32)                :: flags = 0_int32       !< The item's flags (its spec's).
   logical                       :: horizontal = .false.  !< Along x (bars, error bars, inf lines, stems).
   logical                       :: shaded = .false.      !< Filled to y = 0 (lines, stairs: `Shaded`).
   logical                       :: pre_step = .false.    !< Stairs: the step before the point.
   real(real64)                  :: ref = 0.0_real64      !< Stems' base; a pie's start angle [degrees].
   real(real64),     allocatable :: x(:)                  !< Abscissae (or positions).
   real(real64),     allocatable :: y(:)                  !< Ordinates (or values).
   real(real64),     allocatable :: y2(:)                 !< A second ordinate: the other curve, the bars' bases.
   real(real64),     allocatable :: e1(:)                 !< Errors below (radii of bubbles).
   real(real64),     allocatable :: e2(:)                 !< Errors above.
   real(real64),     allocatable :: z(:, :)               !< A heatmap's values (column, row), row 1 at y min.
   real(real64)                  :: bounds(4) = 0.0_real64 !< A heatmap's or image's x min, x max, y min, y max.
   real(real64)                  :: scale(2) = 0.0_real64 !< A heatmap's colour scale (min, max).
   logical                       :: log_scale = .false.   !< ... logarithmic (`ip_field_image(scale='log')`).
   real(real64),     allocatable :: cmap(:, :)            !< Its colormap sampled: RGBA (4, level), evenly from 0 to 1.
   character(len=:), allocatable :: text                  !< A text item's text.
   character(len=:), allocatable :: labels(:)             !< A pie's slice labels.
endtype capture_item

type :: capture_axis
   !< An axis as drawn on the captured frame.
   logical                       :: enabled = .false.     !< In use.
   real(real64)                  :: min = 0.0_real64      !< The range shown: minimum.
   real(real64)                  :: max = 1.0_real64      !< ... maximum.
   integer(int32)                :: scale = CAP_SCALE_LINEAR !< Scale (`CAP_SCALE_*`).
   logical                       :: inverted = .false.    !< Drawn from max to min.
   logical                       :: opposite = .false.    !< On the other side (top for x, right for y).
   logical                       :: grid = .true.         !< Its grid lines drawn.
   character(len=:), allocatable :: label                 !< Label ('' none).
   character(len=:), allocatable :: format                !< Its tick labels' printf format ('%g' default).
endtype capture_axis

type :: plot_capture
   !< A plot as drawn on the captured frame.
   character(len=:),   allocatable :: title               !< Title as shown ('' none).
   real(real64)                    :: width = 0.0_real64  !< Frame's width [pixels].
   real(real64)                    :: height = 0.0_real64 !< Frame's height [pixels].
   type(capture_axis)              :: axes(6)             !< X1, X2, X3, Y1, Y2, Y3.
   logical                         :: legend = .true.     !< Legend shown.
   integer(int32)                  :: legend_loc = 5_int32 !< Its place (ImPlotLocation: north-west 5).
   logical                         :: legend_outside = .false. !< Outside the plot area.
   logical                         :: equal = .false.     !< Same units per pixel on x and y.
   integer(int32)                  :: n = 0_int32         !< Items held.
   type(capture_item), allocatable :: items(:)            !< Items, in drawing order.
endtype plot_capture

abstract interface
   subroutine capture_writer(cap, file, width, height, theme, status, message)
   !< Write a capture to `file` (its extension the format): status 0, or not 0 with `message`.
   import :: plot_capture, int32, real64
   implicit none
   type(plot_capture),            intent(in)  :: cap     !< The capture.
   character(len=*),              intent(in)  :: file    !< File.
   real(real64),                  intent(in)  :: width   !< Page width [pixels] (0: the plot's).
   real(real64),                  intent(in)  :: height  !< Page height [pixels] (0: the plot's).
   character(len=*),              intent(in)  :: theme   !< Theme ('' the writer's default).
   integer(int32),                intent(out) :: status  !< Status.
   character(len=:), allocatable, intent(out) :: message !< Message.
   endsubroutine capture_writer

   subroutine capture_notifier(text, kind)
   !< Tell the user the outcome of a save asked from a plot's menu (a notification).
   import :: int32
   implicit none
   character(len=*), intent(in) :: text !< Text.
   integer(int32),   intent(in) :: kind !< 0 info, 1 success, 2 warning, 3 error.
   endsubroutine capture_notifier
endinterface

logical, protected               :: cap_on = .false.       !< The open plot is captured (checked once per item).
integer(int32)                   :: state = CAP_IDLE       !< The request's state.
character(len=:),    allocatable :: req_title              !< The plot asked for (its title as given).
integer(int32)                   :: req_id = 0_int32       !< ... or its ID (a plot's menu: 0 none, the title then).
logical                          :: req_menu = .false.     !< Asked from the plot's menu (the outcome notified).
character(len=:),    allocatable :: req_file               !< The file ('' keep the capture: `cap_take`).
real(real64)                     :: req_size(2) = 0.0_real64 !< Page size asked (0: the plot's).
character(len=:),    allocatable :: req_theme              !< Theme asked.
integer(int32)                   :: req_frame = 0_int32    !< The frame of the request.
character(len=:),    allocatable :: out_message            !< The outcome's message.
type(plot_capture)               :: cap                    !< The capture being made, or the last one kept.
logical                          :: kept = .false.         !< `cap` holds a kept capture.
procedure(capture_writer), pointer :: writer => null()     !< The writer (figure_app installs it).
procedure(capture_notifier), pointer :: notifier => null() !< The menu's notifier (figure_app installs it).

contains
   subroutine cap_set_writer(w)
   !< Install the writer the captures are handed to.
   procedure(capture_writer) :: w !< Writer.

   writer => w
   endsubroutine cap_set_writer

   subroutine cap_set_notifier(n)
   !< Install the notifier of the saves asked from a plot's menu.
   procedure(capture_notifier) :: n !< Notifier.

   notifier => n
   endsubroutine cap_set_notifier

   function cap_writer_set() result(yes)
   !< Whether a writer is installed.
   logical :: yes !< Installed.

   yes = associated(writer)
   endfunction cap_writer_set

   subroutine cap_request(title, file, width, height, theme, frame, status, message, id, menu)
   !< Ask for the plot titled `title` (as given to `ip_begin_plot`, `##` part included; or the plot of ID `id`, a
   !< plot's menu) to be captured the next time it is drawn, within CAP_FRAMES frames of `frame`, and written to `file`
   !< ('' keeps it for `cap_take`). Status 0; 1 if a request is waiting; 2 if neither a title nor an ID is given, or
   !< no writer is installed for a file. A request from the menu (`menu`) has its outcome notified, not kept.
   character(len=*),              intent(in)  :: title   !< The plot's title.
   character(len=*),              intent(in)  :: file    !< File ('' keep).
   real(real64),                  intent(in)  :: width   !< Page width [pixels] (0: the plot's).
   real(real64),                  intent(in)  :: height  !< Page height [pixels] (0: the plot's).
   character(len=*),              intent(in)  :: theme   !< Theme ('' the writer's default).
   integer(int32),                intent(in)  :: frame   !< The current frame.
   integer(int32),                intent(out) :: status  !< Status.
   character(len=:), allocatable, intent(out) :: message !< Message.
   integer(int32),   intent(in),  optional    :: id      !< The plot's ID (0 or absent: by title).
   logical,          intent(in),  optional    :: menu    !< Asked from the plot's menu.
   integer(int32)                             :: pid     !< ID.

   message = ''
   pid = 0_int32
   if (present(id)) pid = id
   if (state == CAP_WAITING) then
      status = 1_int32
      message = 'a save of the plot "'//req_title//'" is waiting'
      return
   endif
   if (len_trim(title) == 0 .and. pid == 0_int32) then
      status = 2_int32
      message = 'no plot title given'
      return
   endif
   if (len_trim(file) > 0 .and. .not. associated(writer)) then
      status = 2_int32
      message = 'no plot writer installed'
      return
   endif
   status = 0_int32
   req_title = title
   req_id = pid
   req_menu = .false.
   if (present(menu)) req_menu = menu
   req_file = trim(file)
   req_size = [max(0.0_real64, width), max(0.0_real64, height)]
   req_theme = trim(theme)
   req_frame = frame
   state = CAP_WAITING
   out_message = ''
   endsubroutine cap_request

   subroutine cap_cancel()
   !< Forget a waiting request and a kept capture (a new app, a test's reset).

   state = CAP_IDLE
   cap_on = .false.
   kept = .false.
   call cap_reset(cap)
   endsubroutine cap_cancel

   pure function cap_pending() result(yes)
   !< Whether a request waits for its plot.
   logical :: yes !< Waiting.

   yes = state == CAP_WAITING
   endfunction cap_pending

   subroutine cap_open(title, id, width, height, equal, frame)
   !< A plot begins (`pf_begin_plot`): the capture opens if it is the plot asked for; a request whose frames passed
   !< fails.
   character(len=*), intent(in) :: title  !< The plot's title as given.
   integer(int32),   intent(in) :: id     !< Its ID.
   real(real64),     intent(in) :: width  !< Its frame's width [pixels].
   real(real64),     intent(in) :: height !< ... height.
   logical,          intent(in) :: equal  !< Same units per pixel.
   integer(int32),   intent(in) :: frame  !< The current frame.

   if (state /= CAP_WAITING .or. cap_on) return
   if (expired(frame)) return
   if (req_id /= 0_int32) then
      if (id /= req_id) return
   elseif (title /= req_title) then
      return
   endif
   call cap_reset(cap)
   kept = .false.
   cap%width = width
   cap%height = height
   cap%equal = equal
   allocate(cap%items(8))
   cap_on = .true.
   endsubroutine cap_open

   subroutine cap_close(title, axes, legend, legend_loc, legend_outside)
   !< The captured plot ends (`pf_end_plot`): its title, axes and legend added, the capture written (or kept).
   character(len=*),   intent(in) :: title          !< Title as shown ('' none).
   type(capture_axis), intent(in) :: axes(6)        !< Axes as drawn.
   logical,            intent(in) :: legend         !< Legend shown.
   integer(int32),     intent(in) :: legend_loc     !< Its place (ImPlotLocation).
   logical,            intent(in) :: legend_outside !< Outside.
   integer(int32)                 :: status         !< Writer's status.
   character(len=:), allocatable  :: message        !< ... message.

   if (.not. cap_on) return
   cap_on = .false.
   cap%title = title
   cap%axes = axes
   cap%legend = legend
   cap%legend_loc = legend_loc
   cap%legend_outside = legend_outside
   if (len(req_file) == 0) then
      kept = .true.
      state = CAP_DONE
      return
   endif
   call writer(cap, req_file, req_size(1), req_size(2), req_theme, status, message)
   out_message = message ! (on success: what was not saved, '' when everything was)
   if (status == 0_int32) then
      state = CAP_DONE
   else
      state = CAP_FAILED
   endif
   call cap_reset(cap)
   if (req_menu) call menu_outcome()
   endsubroutine cap_close

   subroutine cap_result(frame, file, done, failed, message)
   !< The outcome, once: `done` true when the plot was written (or kept) or the request failed (`failed`, `message`);
   !< then the state is idle again. A request whose plot was not drawn within CAP_FRAMES frames fails.
   integer(int32),                intent(in)  :: frame   !< The current frame.
   character(len=:), allocatable, intent(out) :: file    !< The file ('' until done).
   logical,                       intent(out) :: done    !< Answered.
   logical,                       intent(out) :: failed  !< ... with a failure.
   character(len=:), allocatable, intent(out) :: message !< Its message.

   file = ''
   message = ''
   failed = .false.
   if (state == CAP_WAITING) then
      if (.not. expired(frame)) then
         done = .false.
         return
      endif
   endif
   done = state == CAP_DONE .or. state == CAP_FAILED
   if (.not. done) return
   file = req_file
   failed = state == CAP_FAILED
   message = out_message ! (done: what was not saved; failed: why)
   state = CAP_IDLE
   endsubroutine cap_result

   subroutine cap_menu_save(id, title, ext, frame)
   !< A save asked from a plot's menu: the plot of ID `id` written next time it is drawn to `<title>.<ext>` in the
   !< current folder (the title as shown, its characters other than letters, digits, '-' and '_' as '_'; 'plot' when
   !< it has none), a suffix -2, -3, ... when the file exists (and, for `tex`, its graphics' `.pdf`); the outcome
   !< notified.
   integer(int32),   intent(in) :: id    !< The plot's ID.
   character(len=*), intent(in) :: title !< Its title as shown ('' none).
   character(len=*), intent(in) :: ext   !< 'svg', 'pdf' or 'tex'.
   integer(int32),   intent(in) :: frame !< The current frame.
   character(len=:), allocatable :: base, file, message !< The file's base name, the file, a message.
   integer(int32)               :: k, st !< Suffix, status.
   logical                      :: taken !< The name is taken.

   if (state == CAP_WAITING) then
      if (associated(notifier)) call notifier('a save of the plot "'//req_title//'" is waiting', 2_int32)
      return
   endif
   base = file_base(title)
   file = base//'.'//ext
   k = 1_int32
   do
      inquire(file=file, exist=taken)
      if (.not. taken .and. ext == 'tex') inquire(file=base//suffix(k)//'.pdf', exist=taken)
      if (.not. taken) exit
      k = k + 1_int32
      file = base//suffix(k)//'.'//ext
   enddo
   call cap_request(title, file, 0.0_real64, 0.0_real64, '', frame, st, message, id=id, menu=.true.)
   if (st /= 0_int32 .and. associated(notifier)) call notifier('the plot was not saved: '//message, 3_int32)
   endsubroutine cap_menu_save

   subroutine cap_take(c, found)
   !< The capture kept by a request without a file, moved out.
   type(plot_capture), intent(out) :: c     !< Capture.
   logical,            intent(out) :: found !< There was one.

   found = kept
   if (.not. kept) return
   c%title = cap%title
   c%width = cap%width
   c%height = cap%height
   c%axes = cap%axes
   c%legend = cap%legend
   c%legend_loc = cap%legend_loc
   c%legend_outside = cap%legend_outside
   c%equal = cap%equal
   c%n = cap%n
   call move_alloc(cap%items, c%items)
   kept = .false.
   call cap_reset(cap)
   endsubroutine cap_take

   subroutine cap_reset(c)
   !< A capture emptied.
   type(plot_capture), intent(inout) :: c   !< Capture.
   type(capture_axis)                :: ax0 !< A default axis.
   integer(int32)                    :: i   !< Axis.

   c%title = ''
   c%width = 0.0_real64
   c%height = 0.0_real64
   do i = 1_int32, 6_int32
      c%axes(i) = ax0
   enddo
   c%legend = .true.
   c%legend_loc = 5_int32
   c%legend_outside = .false.
   c%equal = .false.
   c%n = 0_int32
   if (allocated(c%items)) deallocate(c%items)
   endsubroutine cap_reset

   subroutine cap_item_begin(label, in_legend, x_axis, y_axis)
   !< An item shown on the captured plot (the frame's `pf_item_begin`): a new record, kind `CAP_NONE` until its data.
   character(len=*), intent(in) :: label     !< Label.
   logical,          intent(in) :: in_legend !< Listed in the legend.
   integer(int32),   intent(in) :: x_axis    !< Its x axis (1 to 3).
   integer(int32),   intent(in) :: y_axis    !< Its y axis (1 to 3).
   type(capture_item), allocatable :: grown(:) !< Room grown.

   if (.not. cap_on) return
   if (cap%n == size(cap%items, kind=int32)) then
      allocate(grown(2_int32 * cap%n))
      grown(1:cap%n) = cap%items(1:cap%n)
      call move_alloc(grown, cap%items)
   endif
   cap%n = cap%n + 1_int32
   associate(it => cap%items(cap%n))
      it%label = label
      it%in_legend = in_legend
      it%x_axis = x_axis
      it%y_axis = y_axis
   endassociate
   endsubroutine cap_item_begin

   subroutine cap_item_style(line, fill, mline, mfill, weight, marker, marker_size, size, flags)
   !< The last item's resolved style (figure_plot_items' `begin`).
   real(real64),   intent(in) :: line(4)     !< Line colour.
   real(real64),   intent(in) :: fill(4)     !< Fill colour.
   real(real64),   intent(in) :: mline(4)    !< Markers' outline colour.
   real(real64),   intent(in) :: mfill(4)    !< Markers' fill colour.
   real(real64),   intent(in) :: weight      !< Line weight [pixels].
   integer(int32), intent(in) :: marker      !< Marker.
   real(real64),   intent(in) :: marker_size !< Marker radius [pixels].
   real(real64),   intent(in) :: size        !< Whiskers' width [pixels].
   integer(int32), intent(in) :: flags       !< Flags.

   if (.not. cap_on .or. cap%n == 0_int32) return
   associate(it => cap%items(cap%n))
      it%line = line
      it%fill = fill
      it%mline = mline
      it%mfill = mfill
      it%weight = weight
      it%marker = marker
      it%marker_size = marker_size
      it%size = size
      it%flags = flags
   endassociate
   endsubroutine cap_item_style

   subroutine cap_item_data(kind, x, y, y2, e1, e2, z, bounds, scale, log_scale, cmap, ref, size, horizontal, shaded, &
                            pre_step, text)
   !< The last item's kind and data (copied).
   integer(int32),   intent(in)           :: kind       !< Kind (`CAP_*`).
   real(real64),     intent(in), optional :: x(:)       !< Abscissae.
   real(real64),     intent(in), optional :: y(:)       !< Ordinates.
   real(real64),     intent(in), optional :: y2(:)      !< Second ordinates.
   real(real64),     intent(in), optional :: e1(:)      !< Errors below, radii.
   real(real64),     intent(in), optional :: e2(:)      !< Errors above.
   real(real64),     intent(in), optional :: z(:, :)    !< Heatmap values (column, row).
   real(real64),     intent(in), optional :: bounds(4)  !< Bounds.
   real(real64),     intent(in), optional :: scale(2)   !< Colour scale.
   logical,          intent(in), optional :: log_scale  !< ... logarithmic.
   real(real64),     intent(in), optional :: cmap(:, :) !< Colormap samples (4, level).
   real(real64),     intent(in), optional :: ref        !< Base, start angle.
   real(real64),     intent(in), optional :: size       !< Bars' width [plot units].
   logical,          intent(in), optional :: horizontal !< Along x.
   logical,          intent(in), optional :: shaded     !< Filled to 0.
   logical,          intent(in), optional :: pre_step   !< Stairs' step before.
   character(len=*), intent(in), optional :: text       !< Text.

   if (.not. cap_on .or. cap%n == 0_int32) return
   associate(it => cap%items(cap%n))
      it%kind = kind
      if (present(x)) it%x = x
      if (present(y)) it%y = y
      if (present(y2)) it%y2 = y2
      if (present(e1)) it%e1 = e1
      if (present(e2)) it%e2 = e2
      if (present(z)) it%z = z
      if (present(bounds)) it%bounds = bounds
      if (present(scale)) it%scale = scale
      if (present(log_scale)) it%log_scale = log_scale
      if (present(cmap)) it%cmap = cmap
      if (present(ref)) it%ref = ref
      if (present(size)) it%size = size
      if (present(horizontal)) it%horizontal = horizontal
      if (present(shaded)) it%shaded = shaded
      if (present(pre_step)) it%pre_step = pre_step
      if (present(text)) it%text = text
   endassociate
   endsubroutine cap_item_data

   subroutine cap_item_labels(labels)
   !< The last item's labels (a pie's slices).
   character(len=*), intent(in) :: labels(:) !< Labels.

   if (.not. cap_on .or. cap%n == 0_int32) return
   cap%items(cap%n)%labels = labels
   endsubroutine cap_item_labels

   subroutine cap_annotation(x, y, text, color, x_axis, y_axis, vertical)
   !< A text at a point of the plot (an annotation, `ip_text`) as a text item of its own, in the legend never.
   real(real64),     intent(in)           :: x, y     !< Point [plot units].
   character(len=*), intent(in)           :: text     !< Text.
   real(real64),     intent(in)           :: color(4) !< Its colour.
   integer(int32),   intent(in)           :: x_axis   !< x axis (1 to 3).
   integer(int32),   intent(in)           :: y_axis   !< y axis (1 to 3).
   logical,          intent(in), optional :: vertical !< Written bottom to top.
   logical                                :: horz     !< Horizontal.

   if (.not. cap_on) return
   horz = .true.
   if (present(vertical)) horz = .not. vertical
   call cap_item_begin('', .false., x_axis, y_axis)
   cap%items(cap%n)%line = color
   call cap_item_data(CAP_TEXT, x=[x], y=[y], horizontal=horz, text=text)
   endsubroutine cap_annotation

   function cap_last_is(kind, label) result(yes)
   !< Whether the last item captured is of `kind` and `label` (a field image's own image, shown).
   integer(int32),   intent(in) :: kind  !< Kind.
   character(len=*), intent(in) :: label !< Label.
   logical                      :: yes   !< It is.

   yes = .false.
   if (.not. cap_on .or. cap%n == 0_int32) return
   yes = cap%items(cap%n)%kind == kind
   if (yes) yes = cap%items(cap%n)%label == label
   endfunction cap_last_is

   ! private

   function expired(frame) result(yes)
   !< A waiting request whose frames passed fails (its plot was not drawn).
   integer(int32), intent(in) :: frame !< The current frame.
   logical                    :: yes   !< Expired.

   yes = .false.
   if (state /= CAP_WAITING) return
   if (frame - req_frame <= CAP_FRAMES) return
   yes = .true.
   state = CAP_FAILED
   cap_on = .false.
   out_message = 'no plot titled "'//req_title//'" was drawn'
   if (req_menu) call menu_outcome()
   endfunction expired

   subroutine menu_outcome()
   !< The outcome of a save asked from a plot's menu, notified; the state idle again (no program polls it).

   if (associated(notifier)) then
      if (state == CAP_DONE) then
         if (len(out_message) > 0) then
            call notifier('Saved '//req_file//'; not saved: '//out_message, 2_int32)
         else
            call notifier('Saved '//req_file, 1_int32)
         endif
      else
         call notifier('The plot was not saved: '//out_message, 3_int32)
      endif
   endif
   state = CAP_IDLE
   req_menu = .false.
   endsubroutine menu_outcome

   pure function file_base(title) result(base)
   !< A file's base name from a plot's title: letters, digits, '-' and '_' kept, the rest '_'; 'plot' when empty.
   character(len=*), intent(in)  :: title !< Title as shown.
   character(len=:), allocatable :: base  !< Base name.
   integer                       :: k     !< Character.
   character                     :: ch    !< ... it.

   base = trim(adjustl(title))
   do k = 1, len(base)
      ch = base(k:k)
      if (.not. ((ch >= 'a' .and. ch <= 'z') .or. (ch >= 'A' .and. ch <= 'Z') .or. (ch >= '0' .and. ch <= '9') .or. &
                 ch == '-' .or. ch == '_')) base(k:k) = '_'
   enddo
   if (len(base) == 0) base = 'plot'
   endfunction file_base

   pure function suffix(k) result(s)
   !< '' for 1, '-k' else.
   integer(int32), intent(in)    :: k !< Number.
   character(len=:), allocatable :: s !< Suffix.
   character(len=12)             :: b !< Buffer.

   s = ''
   if (k <= 1_int32) return
   write(b, '(I0)') k
   s = '-'//trim(b)
   endfunction suffix
endmodule figure_plot_capture
