!< figure_test_foresight_corpus, foresight's gallery drawn by FIGURE: goldens, and the corpus of scripts/foresight_corpus.py.
program figure_test_foresight_corpus
!< figure_test_foresight_corpus, foresight's gallery drawn by FIGURE: goldens, and the corpus of scripts/foresight_corpus.py.
!<
!< szaghi/figure#17 1.4. Each page is a gallery script of foresight's (its cookbook's `cb_*.gp`) run by foresight's
!< interpreter, its figure drawn headless in a `foresight_view` at its page size and the page's rectangle saved
!< (`app%save_image`) on the frame after its layout (a texture made on a frame shows from the next).
!<
!< - No argument (the suite): the dozen scripts of src/tests/data/foresight, one per family (2-D styles and fills, the
!<   key, TeX math, a map, images, 3-D surfaces, a multiplot, a theme, polar, rotated labels), each page compared with
!<   its golden there (`<script>.golden.png`, test_compare_image's defaults). The test runs itself in
!<   build/figure_test_foresight_corpus, a copy of that directory (the scripts read their data files by relative
!<   names), removed at the end.
!< - `--run DIR [--window]`: that run, in the current directory, against the goldens of DIR; with `--window`, in a
!<   window on the GPU (szaghi/figure#17 G1), each page within window_check.py's tolerance of its golden (6 a channel)
!<   but for at most 1 % of its pixels (the GPU's anti-aliasing of edges is not the CPU renderer's), the counts
!<   printed.
!< - `--logs`: the gallery's pretend solver's logs (`run.dat`, `run.csv`, foresight's docs/examples/src/solver.f90),
!<   which its scripts read, written in the current directory, as foresight's foresight_device_test writes them.
!< - `--corpus [LIST]`: every script listed in LIST (default `corpus.list`) in the current directory (one file name a
!<   line), its page saved as `<script>.figure.png` and the same figure saved by foresight as `<script>.foresight.svg`;
!<   one line a script,
!<   `page <script> <width> <height> ok <layout ms>` (the time FIGURE took to lay the page out, the second time: the
!<   fonts and the textures made) or `page <script> <width> <height> failed <reason>`. scripts/foresight_corpus.py
!<   runs it, a script a process, and scores the pairs.
!<
!< nvfortran 26.9: built with `-mp` (FIGURE's test mode), foresight's script interpreter loops forever on some
!< expressions (`2*x*4`, `2*(x/4)`: its parser's loop over the host's token is read once, docs/guide/known-issues.md);
!< the suite skips the two of its pages that meet it (cb_key_layout, cb_math), saying so.
use, intrinsic :: iso_fortran_env, only : int32, int64, real64, output_unit, error_unit
use figure, only : app_object, FIG_OK, figure_last_error, ig_begin, ig_end, ig_set_next_window, &
                   ImGuiWindowFlags_NoDecoration
use figure_foresight, only : foresight_view
use figure_testing, only : test_compare_image
use foresight, only : I4P, R8P, script_object

implicit none
character(len=*), parameter :: RUN_DIR = 'build/figure_test_foresight_corpus' !< The suite's run directory.
character(len=*), parameter :: DATA_DIR = 'src/tests/data/foresight'          !< The scripts and goldens.
integer(int32),   parameter :: DW = 1600_int32 !< Display width [pixels].
integer(int32),   parameter :: DH = 1400_int32 !< Display height [pixels] (cb_colormaps_all: 1280).
integer(int32),   parameter :: NG = 13_int32   !< The suite's scripts.
character(len=24), parameter :: GOLDEN(NG) = [character(len=24) :: 'cb_dashes', 'cb_fill_color', 'cb_key_layout',      &
   'cb_math', 'cb_map_pm3d', 'cb_image_vfd', 'cb_rgbimage', 'cb_view3d_surface', 'cb_view3d_hidden',                  &
   'cb_multiplot_margins', 'cb_donut_vfd', 'cb_polar_fill', 'cb_label_rotate'] !< The suite's scripts (no extension).
type(app_object)              :: app      !< Application.
character(len=1024)           :: arg      !< A command argument.
character(len=1024)           :: goldens  !< The goldens' directory (`--run`).
character(len=512)            :: line     !< A script's name from the list.
character(len=:), allocatable :: reason   !< Why a page failed.
integer(int32)                :: s        !< Status.
integer(int32)                :: u        !< List unit.
integer(int32)                :: k        !< Script.
integer(int32)                :: w, h     !< A page's size [pixels].
logical                       :: ok(NG)   !< Per golden.
logical                       :: drawn    !< A page drawn and saved.
logical                       :: window   !< `--window`: on the GPU.
real(real64)                  :: ms       !< A page's layout [ms] (`--corpus`).
integer(int64)                :: nfail    !< Pixels over the tolerance (`--window`).

window = .false.
call get_command_argument(1, arg)
select case (trim(arg))
case ('')
   ! the parent: the run directory made from the data, the test run there, the directory removed
   call get_command_argument(0, arg)
   if (arg(1:1) /= '/') arg = '"$OLDPWD"/'//trim(arg)
   call execute_command_line('rm -rf '//RUN_DIR//' && mkdir -p '//RUN_DIR//' && cp '//DATA_DIR//'/*.gp '// &
                             DATA_DIR//'/*.dat '//RUN_DIR//'/ && cd '//RUN_DIR//' && '//trim(arg)//      &
                             ' --run "$OLDPWD"/'//DATA_DIR, exitstat=s)
   call execute_command_line('rm -rf '//RUN_DIR)
   if (s /= 0_int32) error stop 1
   stop
case ('--run')
   call get_command_argument(2, goldens)
   call get_command_argument(3, arg)
   window = trim(arg) == '--window'
   if (window) then
      call app%init('figure_test_foresight_corpus', 1000_int32, 800_int32, vsync=.false.)
      call app%set_lazy(.false.)
   else
      call app%init_headless(DW, DH)
   endif
   ok = .false.
   do k = 1_int32, NG
#if defined(__NVCOMPILER)
      ! nvfortran 26.9 with -mp: foresight's parser loops forever on these two (the program's notes)
      if (trim(GOLDEN(k)) == 'cb_key_layout' .or. trim(GOLDEN(k)) == 'cb_math') then
         ok(k) = .true.
         write(output_unit, '(A)') trim(GOLDEN(k))//': skipped (nvfortran 26.9 -mp: foresight''s parser loops, '// &
                                   'docs/guide/known-issues.md)'
         cycle
      endif
#endif
      call page(trim(GOLDEN(k))//'.gp', trim(GOLDEN(k))//'.png', '', w, h, drawn, reason)
      if (drawn .and. window) then
         ok(k) = test_compare_image(trim(GOLDEN(k))//'.png', trim(goldens)//'/'//trim(GOLDEN(k))//'.golden.png', &
                                    threshold=6_int32, max_failed=int(w, int32) * int(h, int32) / 100_int32,  &
                                    failed=nfail, stat=s) .and. s == FIG_OK
         reason = 'pixels over 6: '//itoa(nfail)//' of '//itoa(int(w, int64) * int(h, int64))
      elseif (drawn) then
         ok(k) = test_compare_image(trim(GOLDEN(k))//'.png', trim(goldens)//'/'//trim(GOLDEN(k))//'.golden.png', &
                                    stat=s) .and. s == FIG_OK
         if (.not. ok(k)) reason = figure_last_error()
      endif
      write(output_unit, '(A,L1,2A)') trim(GOLDEN(k))//': ', ok(k), ' ', reason
   enddo
   call app%destroy()
   write(output_unit, '(A,L1)') 'Are all tests passed? ', all(ok)
   if (.not. all(ok)) error stop 1
case ('--logs')
   call solver_logs()
case ('--corpus')
   window = .false.
   call get_command_argument(2, goldens)
   if (len_trim(goldens) == 0) goldens = 'corpus.list'
   call app%init_headless(DW, DH)
   open(newunit=u, file=trim(goldens), status='old', action='read', iostat=s)
   if (s /= 0_int32) error stop 'figure_test_foresight_corpus: the list of scripts not found'
   do
      read(u, '(A)', iostat=s) line
      if (s /= 0_int32) exit
      if (len_trim(line) == 0) cycle
      k = index(line, '.gp', back=.true.)
      if (k == 0_int32) k = len_trim(line) + 1_int32
      call page(trim(line), line(1:k - 1)//'.figure.png', line(1:k - 1)//'.foresight.svg', w, h, drawn, reason, ms)
      if (drawn) then
         write(output_unit, '(A,2(1X,I0),A,F0.3)') 'page '//line(1:k - 1), w, h, ' ok ', ms
      else
         write(output_unit, '(A,2(1X,I0),2A)') 'page '//line(1:k - 1), w, h, ' failed ', reason
      endif
      flush(output_unit)
   enddo
   close(u)
   call app%destroy()
case default
   write(error_unit, '(A)') 'figure_test_foresight_corpus: unknown argument '//trim(arg)
   error stop 2
endselect

contains
   subroutine page(script, png, svg, w, h, drawn, reason, ms)
   !< The script's figure drawn headless at its page size, its page saved as `png`; with `svg`, the figure saved by
   !< foresight too.
   character(len=*),              intent(in)  :: script !< The script's file.
   character(len=*),              intent(in)  :: png    !< FIGURE's page.
   character(len=*),              intent(in)  :: svg    !< foresight's page ('' for none).
   integer(int32),                intent(out) :: w, h   !< The page's size [pixels].
   logical,                       intent(out) :: drawn  !< Drawn and saved.
   character(len=:), allocatable, intent(out) :: reason !< Why not.
   real(real64),        intent(out), optional :: ms     !< The page's layout, laid out a second time [ms].
   type(script_object)                        :: interp !< foresight's interpreter.
   type(foresight_view)                       :: view   !< The page's view.
   character(len=:), allocatable              :: iomsg  !< foresight's message.
   character(len=:), allocatable              :: path   !< The saved file.
   integer(I4P)                               :: ios    !< foresight's status.
   integer(int32)                             :: f      !< Frame.
   integer(int32)                             :: st     !< Status.
   logical                                    :: done   !< The page saved.
   integer(int32)                             :: app_width, app_height !< The display [pixels].

   drawn = .false.
   reason = ''
   app_width = DW
   app_height = DH
   if (window) then
      app_width = 1000_int32
      app_height = 800_int32
   endif
   w = 0_int32
   h = 0_int32
   call interp%init('figure_test_foresight_corpus.svg')
   call interp%run_file(script, ios, iomsg)
   if (ios /= 0_I4P) then
      reason = 'script: '//iomsg
      return
   endif
   w = nint(interp%figure%width, int32)
   h = nint(interp%figure%height, int32)
   if (w > app_width - 32_int32 .or. h > app_height - 32_int32 .or. w < 1_int32 .or. h < 1_int32) then
      reason = 'page size out of the display'
      return
   endif
   done = .false.
   do f = 1_int32, 8_int32
      if (.not. app%next_frame()) exit
      call ig_set_next_window(0.0_real64, 0.0_real64, real(app_width, real64), real(app_height, real64), always=.true.)
      if (ig_begin('corpus', flags=ImGuiWindowFlags_NoDecoration)) call view%draw('page', interp%figure, stat=st)
      call ig_end()
      if (st /= FIG_OK) then
         reason = 'draw: '//figure_last_error()
         exit
      endif
      ! laid out again on the third frame, warm (the page's fonts baked, its textures made), for its time
      if (f == 3_int32) call view%invalidate()
      ! the frame after the layout, drawn from the view's tape: its images shown
      if (f == 2_int32) call app%save_image(png, view%event%origin(1), view%event%origin(2),                    &
                                            view%event%origin(1) + real(w, real64),                            &
                                            view%event%origin(2) + real(h, real64), stat=st)
      if (f > 2_int32 .and. .not. done) call app%image_result(path, done)
      if (done .and. f >= 4_int32) exit
   enddo
   if (present(ms)) ms = 1.0e3_real64 * view%render_seconds
   call view%release()
   if (.not. done .or. len(reason) > 0) then
      if (len(reason) == 0) reason = 'the page was not saved: '//figure_last_error()
      return
   endif
   drawn = .true.
   if (len(svg) == 0) return
   call interp%figure%save(svg, iostat=ios, iomsg=iomsg)
   if (ios /= 0_I4P) then
      drawn = .false.
      reason = 'save: '//iomsg
   endif
   endsubroutine page

   function itoa(n) result(str)
   !< An integer, written.
   integer(int64), intent(in)    :: n   !< Integer.
   character(len=:), allocatable :: str !< Its digits.
   character(len=24)             :: buf !< Buffer.

   write(buf, '(I0)') n
   str = trim(buf)
   endfunction itoa

   subroutine solver_logs()
   !< The logs of the gallery's pretend flow solver (foresight's docs/examples/src/solver.f90), which its scripts read:
   !< `run.dat` (iteration, three residuals, drag coefficient and its error, a restart at iteration 60) and `run.csv`,
   !< as foresight's foresight_device_test writes them.
   integer(I4P) :: dat    !< run.dat unit.
   integer(I4P) :: csv    !< run.csv unit.
   integer(I4P) :: it     !< Iteration.
   real(R8P)    :: t      !< Iteration as a real.
   real(R8P)    :: rho    !< Continuity residual.
   real(R8P)    :: mom    !< Momentum residual.
   real(R8P)    :: energy !< Energy residual.
   real(R8P)    :: cd     !< Drag coefficient.
   real(R8P)    :: dcd    !< Its error.

   open(newunit=dat, file='run.dat', status='replace', action='write')
   open(newunit=csv, file='run.csv', status='replace', action='write')
   write(dat, '(A)') '# iteration  continuity  momentum  energy  cd  dcd'
   write(csv, '(A)') 'iteration,continuity,momentum,energy,cd,dcd'
   do it = 1_I4P, 120_I4P
      t = real(it, R8P)
      rho = 10.0_R8P**(-0.045_R8P * t) * (1.0_R8P + 0.35_R8P * sin(t / 3.0_R8P))
      mom = 10.0_R8P**(-0.040_R8P * t - 0.4_R8P) * (1.0_R8P + 0.25_R8P * cos(t / 4.0_R8P))
      energy = 10.0_R8P**(-0.050_R8P * t + 0.3_R8P)
      cd = 0.30_R8P + 0.25_R8P * exp(-t / 25.0_R8P) * cos(t / 6.0_R8P)
      dcd = 0.04_R8P / sqrt(t)
      if (it == 61_I4P) write(dat, '(A)') ''
      write(dat, '(I0,5(1X,ES12.5E2))') it, rho, mom, energy, cd, dcd
      write(csv, '(I0,5(",",ES12.5E2))') it, rho, mom, energy, cd, dcd
   enddo
   close(dat)
   close(csv)
   endsubroutine solver_logs
endprogram figure_test_foresight_corpus
