!< foresight_mesh_xh5f, the XH5F files of MOTIOn (HDF5) read into a mesh.
module foresight_mesh_xh5f
!< foresight_mesh_xh5f, the XH5F files of MOTIOn (HDF5) read into a mesh.
!<
!< MOTIOn (szaghi/MOTIOn) writes a checkpoint as one HDF5 file per MPI rank, `<run>-<iteration>-proc<rank>.h5`, and one
!< XDMF file, `<run>-<iteration>.xdmf`. The HDF5 files are flat: for each block `<block>` the datasets
!<
!< - `<block>-origin` and `<block>-dxdydz` (a uniform block), in the order z, y, x: the corner of the first cell
!<   stored and the cell sizes; or `<block>-x`, `<block>-y`, `<block>-z` (a rectilinear one), the cell faces;
!< - `<block>-<field>`, the values at the centres of the cells stored, i fastest;
!< - `<block>-time_iteration`.
!<
!< They do not say how many ghost layers they hold nor which axes the run does not vary along: the caller gives both, and
!< an error tells what is missing. Ghost layers that cannot be right are refused: too few make the blocks overlap, too
!< many leave no two of them touching. The time is in the XDMF file, read if it is there.
!<
!< `open` reads the blocks; `load` the values, of the fields and blocks asked for only. HDF5 is read through the bindings
!< of VTKFortran (`vtk_fortran_hdf5`), stubs unless foresight is built with `-DVTKFORTRAN_USE_HDF5` (the fobis modes
!< `*-hdf5`): without it every call returns an error naming them. This is the only module that uses them.
!<
!< `find_step` finds the checkpoint of an iteration of a run, or its newest complete one: while a run goes on, the ranks
!< write their files one after the other, and the XDMF file comes last. A checkpoint is complete when the XDMF file is
!< there to its end and every rank's file can be opened and holds every field of its blocks. In a run without XDMF
!< files it has as many rank files as the others.
use, intrinsic :: ieee_arithmetic, only : ieee_quiet_nan, ieee_value
use foresight_format, only : int_str
use foresight_mesh, only : MESH_NAME_LEN, mesh_object
use foresight_sys, only : command_output
use penf, only : I4P, I8P, R8P
use vtk_fortran_hdf5, only : h5_dataset_dims, h5_dataset_read, h5_file_close, h5_file_open, h5_group_names, hid_kind, &
                             is_hdf5_enabled

implicit none
private
public :: FILE_NAME_LEN
public :: find_step
public :: rank_file
public :: STEP_LAST
public :: xh5f_object
public :: XH5F_NEEDS_HDF5

integer(I4P),     parameter :: FILE_NAME_LEN = 1024_I4P !< Length of a file name.
character(len=*), parameter :: XH5F_NEEDS_HDF5 = 'reading HDF5 files needs foresight built with HDF5 (the fobis '// &
                                                 'modes foresight-gnu-hdf5, foresight-static-gnu-hdf5, ...)' !< Error.
integer(I8P),     parameter :: STEP_LAST = -1_I8P !< The newest complete checkpoint, as an iteration.
character(len=*), parameter :: RANK_MARK = '-proc' !< What precedes the rank in a file name.
character(len=1), parameter :: AXIS_NAME(3) = ['x', 'y', 'z'] !< Axis names, for the messages.

type :: xh5f_object
   !< A checkpoint: its files.
   character(len=FILE_NAME_LEN), allocatable :: files(:) !< Files, one per rank.
   contains
      procedure, pass(self) :: open => open_checkpoint !< Read the blocks of a checkpoint.
      procedure, pass(self) :: load                    !< Read fields of blocks.
endtype xh5f_object

contains
   subroutine open_checkpoint(self, file, mesh, ghosts, null_axis, iostat, iomsg)
   !< Read the blocks of the checkpoint `file`, one of its rank files (the others are found by their names) or a single
   !< file, into `mesh`, without the values of its fields (`load`).
   class(xh5f_object),            intent(inout)        :: self         !< Checkpoint.
   character(len=*),              intent(in)           :: file         !< A file of it.
   type(mesh_object),             intent(inout)        :: mesh         !< Mesh.
   integer(I4P),                  intent(in), optional :: ghosts(2,3)  !< Ghost layers stored.
   logical,                       intent(in), optional :: null_axis(3) !< Axes the run does not vary along.
   integer(I4P),                  intent(out)          :: iostat       !< 0 on success.
   character(len=:), allocatable, intent(out)          :: iomsg        !< Error message.
   integer(hid_kind)                                   :: h5           !< File identifier.
   integer(I4P)                                        :: nblocks      !< Blocks.
   integer(I4P)                                        :: closed       !< Status of a file's closing.
   integer(I4P)                                        :: b, f         !< Counters.

   iostat = 0_I4P
   iomsg = ''
   if (.not. is_hdf5_enabled) then
      call fail(trim(file)//': '//XH5F_NEEDS_HDF5, iostat, iomsg)
      return
   endif
   call find_files(file, self%files, iostat, iomsg)
   if (iostat /= 0_I4P) return
   if (.not. present(ghosts)) then
      call fail(trim(file)//': the file does not say how many ghost layers it holds: give them (`ghosts 0` for none)', &
                iostat, iomsg)
      return
   endif
   if (any(ghosts < 0_I4P)) then
      call fail(trim(file)//': negative ghost layers', iostat, iomsg)
      return
   endif
   ! the blocks and the fields are counted first, then read
   nblocks = 0_I4P
   do f = 1_I4P, size(self%files, kind=I4P)
      if (h5_file_open(trim(self%files(f)), h5) /= 0_I4P) then
         call fail(trim(self%files(f))//': not an HDF5 file, or incomplete', iostat, iomsg)
         return
      endif
      call count_blocks(h5, trim(self%files(f)), f == 1_I4P, mesh, nblocks, iostat, iomsg)
      closed = h5_file_close(h5) ! closed whatever happened
      if (closed /= 0_I4P .and. iostat == 0_I4P) call fail(trim(self%files(f))//': cannot be closed', iostat, iomsg)
      if (iostat /= 0_I4P) return
   enddo
   call size_mesh(mesh, nblocks)
   b = 0_I4P
   do f = 1_I4P, size(self%files, kind=I4P)
      if (h5_file_open(trim(self%files(f)), h5) /= 0_I4P) then
         call fail(trim(self%files(f))//': not an HDF5 file, or incomplete', iostat, iomsg)
         return
      endif
      call read_blocks(h5, trim(self%files(f)), f, ghosts, mesh, b, iostat, iomsg)
      closed = h5_file_close(h5) ! closed whatever happened
      if (closed /= 0_I4P .and. iostat == 0_I4P) call fail(trim(self%files(f))//': cannot be closed', iostat, iomsg)
      if (iostat /= 0_I4P) return
   enddo
   if (present(null_axis)) then
      mesh%null_axis = null_axis
   else
      call axes_known(mesh, file, iostat, iomsg)
      if (iostat /= 0_I4P) return
   endif
   call mesh%check(iostat, iomsg)
   if (iostat /= 0_I4P) then
      iomsg = trim(file)//': '//iomsg//' (more ghost layers than given?)'
      return
   endif
   if (nblocks > 1_I4P) then
      if (.not. any_touch(mesh)) then
         call fail(trim(file)//': no two blocks touch (fewer ghost layers than given?)', iostat, iomsg)
         return
      endif
   endif
   mesh%time = xdmf_time(xdmf_of(trim(self%files(1))))
   endsubroutine open_checkpoint

   subroutine load(self, mesh, fields, blocks, iostat, iomsg)
   !< Read the values of the fields `fields` (indexes in the mesh) on the blocks `blocks`, where not read yet.
   class(xh5f_object),            intent(in)    :: self      !< Checkpoint.
   type(mesh_object),             intent(inout) :: mesh      !< Mesh.
   integer(I4P),                  intent(in)    :: fields(:) !< Fields.
   logical,                       intent(in)    :: blocks(:) !< Blocks wanted.
   integer(I4P),                  intent(out)   :: iostat    !< 0 on success.
   character(len=:), allocatable, intent(out)   :: iomsg     !< Error message.
   integer(hid_kind)                            :: h5        !< File identifier.
   real(R8P), allocatable                       :: x(:)      !< Values read.
   character(len=:), allocatable                :: name      !< Dataset.
   integer(I4P)                                 :: n(3)      !< Cells stored.
   logical                                      :: opened    !< The file is open.
   integer(I4P)                                 :: b, f, k   !< Counters.

   iostat = 0_I4P
   iomsg = ''
   do f = 1_I4P, size(self%files, kind=I4P)
      opened = .false.
      do b = 1_I4P, size(mesh%blocks, kind=I4P)
         if (mesh%blocks(b)%file /= f .or. .not. blocks(b)) cycle
         n = mesh%blocks(b)%stored()
         do k = 1_I4P, size(fields, kind=I4P)
            if (allocated(mesh%blocks(b)%fields(fields(k))%v)) cycle
            if (.not. opened) then
               if (h5_file_open(trim(self%files(f)), h5) /= 0_I4P) then
                  call fail(trim(self%files(f))//': not an HDF5 file, or incomplete', iostat, iomsg)
                  return
               endif
               opened = .true.
            endif
            name = trim(mesh%blocks(b)%name)//'-'//trim(mesh%field_names(fields(k)))
            if (h5_dataset_read(h5, name, x) /= 0_I4P) then
               call fail(trim(self%files(f))//': the dataset '//name//' cannot be read', iostat, iomsg)
            elseif (size(x, kind=I8P) /= product(int(n, I8P))) then
               call fail(trim(self%files(f))//': the dataset '//name//' has not the shape of its block', iostat, iomsg)
            endif
            if (iostat /= 0_I4P) then
               if (h5_file_close(h5) /= 0_I4P) return
               return
            endif
            allocate(mesh%blocks(b)%fields(fields(k))%v(n(1), n(2), n(3)))
            call unpack_values(x, n, mesh%blocks(b)%fields(fields(k))%v)
         enddo
      enddo
      if (opened) then
         if (h5_file_close(h5) /= 0_I4P) then
            call fail(trim(self%files(f))//': cannot be closed', iostat, iomsg)
            return
         endif
      endif
   enddo
   endsubroutine load

   subroutine find_step(run, step, file, found, iostat, iomsg, known)
   !< The checkpoint of the iteration `step` of `run`, or its newest complete one (STEP_LAST): `file`, that of its first
   !< rank, and `found`, its iteration. `run` is what the names of its files start with, `out/wedge` of
   !< `out/wedge-000006553-proc000000.h5`, or one of them. Only checkpoints after the iteration `known` are looked at for
   !< the newest: if none is complete `file` is empty and `found` is `known`, no error.
   character(len=*),              intent(in)           :: run    !< Run.
   integer(I8P),                  intent(in)           :: step   !< Iteration, or STEP_LAST.
   character(len=:), allocatable, intent(out)          :: file   !< File of the first rank.
   integer(I8P),                  intent(out)          :: found  !< Iteration.
   integer(I4P),                  intent(out)          :: iostat !< 0 on success.
   character(len=:), allocatable, intent(out)          :: iomsg  !< Error message.
   integer(I8P),                  intent(in), optional :: known  !< Iteration known already.
   character(len=:), allocatable                       :: base   !< Start of the file names, its directory included.
   character(len=:), allocatable                       :: folder !< Directory, with its slash.
   character(len=:), allocatable                       :: list   !< Its files, one a line.
   character(len=FILE_NAME_LEN), allocatable           :: names(:) !< First rank's file of each iteration.
   integer(I8P), allocatable                           :: steps(:) !< Iterations.
   integer(I4P), allocatable                           :: ranks(:) !< Files of each.
   integer(I8P)                                        :: after  !< Iterations looked at are above.
   integer(I8P)                                        :: it     !< An iteration.
   integer(I4P)                                        :: status !< Exit status.
   integer(I4P)                                        :: n      !< Iterations.
   integer(I4P)                                        :: p, q, k, j !< Counters.

   iostat = 0_I4P
   iomsg = ''
   file = ''
   after = -1_I8P
   if (present(known)) after = known
   found = after
   if (.not. is_hdf5_enabled) then
      call fail(trim(run)//': '//XH5F_NEEDS_HDF5, iostat, iomsg)
      return
   endif
   base = run_of(trim(run))
   k = index(base, '/', back=.true.)
   folder = base(1:k)
   base = base(k + 1:)
   if (len(folder) == 0) then
      call command_output('ls -1 .', list, status)
   else
      call command_output('ls -1 '//shell_quoted(folder), list, status)
   endif
   ! the iterations: at most one per line
   n = 0_I4P
   p = 1_I4P
   do while (p <= len(list))
      n = n + 1_I4P
      q = index(list(p:), new_line('a'))
      if (q == 0_I4P) exit
      p = p + q
   enddo
   allocate(names(n), steps(n), ranks(n))
   ranks = 0_I4P
   n = 0_I4P
   p = 1_I4P
   do while (p <= len(list))
      q = index(list(p:), new_line('a'))
      if (q == 0_I4P) q = len(list) - p + 2_I4P
      call step_of(list(p:p + q - 2), base, it)
      if (it >= 0_I8P) then
         k = 0_I4P
         do j = 1_I4P, n
            if (steps(j) == it) k = j
         enddo
         if (k == 0_I4P) then
            n = n + 1_I4P
            k = n
            steps(n) = it
            names(n) = folder//rank_file(list(p:p + q - 2), 0_I4P)
         endif
         ranks(k) = ranks(k) + 1_I4P
      endif
      p = p + q
   enddo
   if (step /= STEP_LAST) then
      do j = 1_I4P, n
         if (steps(j) /= step) cycle
         file = trim(names(j))
         found = step
         return
      enddo
      call fail(folder//base//': no checkpoint of the iteration '//int_str(step), iostat, iomsg)
      return
   endif
   ! the newest first
   do
      k = 0_I4P
      do j = 1_I4P, n
         if (steps(j) <= after) cycle
         if (k == 0_I4P) then
            k = j
         elseif (steps(j) > steps(k)) then
            k = j
         endif
      enddo
      if (k == 0_I4P) exit
      if (is_complete(trim(names(k)), ranks(k), maxval(ranks(1:n)), n == 1_I4P, any_xdmf(names(1:n)))) then
         file = trim(names(k))
         found = steps(k)
         return
      endif
      steps(k) = -1_I8P
   enddo
   if (.not. present(known)) call fail(folder//base//': no complete checkpoint (files '//base// &
                                       '-<iteration>-proc<rank>.h5)', iostat, iomsg)
   endsubroutine find_step

   pure function run_of(name) result(run)
   !< The run a name stands for: a checkpoint's file without its iteration, rank and extension; else the name.
   character(len=*), intent(in)  :: name !< Name.
   character(len=:), allocatable :: run  !< Run.
   integer(I4P)                  :: k    !< Position.

   run = name
   if (index(name, RANK_MARK, back=.true.) == 0) return
   k = index(name, RANK_MARK, back=.true.) - 1_I4P
   do while (k > 0_I4P)
      if (index('0123456789', name(k:k)) == 0) exit
      k = k - 1_I4P
   enddo
   if (k < 1_I4P) return
   if (name(k:k) == '-' .and. k < index(name, RANK_MARK, back=.true.) - 1) run = name(1:k - 1)
   endfunction run_of

   pure subroutine step_of(name, base, step)
   !< The iteration of a rank's file of the run `base`, -1 for another file.
   character(len=*), intent(in)  :: name !< File name.
   character(len=*), intent(in)  :: base !< Run.
   integer(I8P),     intent(out) :: step !< Iteration.
   integer(I4P)                  :: first, last !< Digits.
   integer(I4P)                  :: ios  !< Status.

   step = -1_I8P
   if (len(name) < len(base) + len(RANK_MARK) + 6) return
   if (name(1:len(base) + 1) /= base//'-') return
   first = len(base) + 2_I4P
   last = first - 1_I4P
   do while (last < len(name))
      if (index('0123456789', name(last + 1:last + 1)) == 0) exit
      last = last + 1_I4P
   enddo
   if (last < first .or. last - first > 17_I4P) return
   if (index(name(last + 1:), RANK_MARK) /= 1) return
   if (len(name) < 3) return
   if (name(len(name) - 2:) /= '.h5') return
   if (verify(name(last + 1 + len(RANK_MARK):len(name) - 3), '0123456789') > 0) return
   read(name(first:last), *, iostat=ios) step
   if (ios /= 0_I4P) step = -1_I8P
   endsubroutine step_of

   pure function shell_quoted(text) result(quoted)
   !< `text` as one word of a shell command.
   character(len=*), intent(in)  :: text   !< Text.
   character(len=:), allocatable :: quoted !< Quoted text.
   integer(I4P)                  :: k      !< Counter.

   quoted = "'"
   do k = 1_I4P, len(text, kind=I4P)
      if (text(k:k) == "'") then
         quoted = quoted//"'\''"
      else
         quoted = quoted//text(k:k)
      endif
   enddo
   quoted = quoted//"'"
   endfunction shell_quoted

   function any_xdmf(names) result(yes)
   !< Whether the run writes XDMF files: one is beside a checkpoint.
   character(len=*), intent(in) :: names(:) !< First rank's file of each checkpoint.
   logical                      :: yes      !< It does.
   integer(I4P)                 :: k        !< Counter.

   yes = .false.
   do k = 1_I4P, size(names, kind=I4P)
      inquire(file=xdmf_of(trim(names(k))), exist=yes)
      if (yes) return
   enddo
   endfunction any_xdmf

   function is_complete(file, ranks, most, alone, with_xdmf) result(yes)
   !< Whether a checkpoint is complete: its XDMF file, if the run writes them, ends and every rank it names has its file;
   !< without one, it has as many files as the other checkpoints (`most`), and is not the only one (nothing tells then
   !< how many ranks there are); each file opens and holds all its fields.
   character(len=*), intent(in)  :: file      !< First rank's file.
   integer(I4P),     intent(in)  :: ranks     !< Rank files there are.
   integer(I4P),     intent(in)  :: most      !< Most rank files of a checkpoint of the run.
   logical,          intent(in)  :: alone     !< The only checkpoint of the run.
   logical,          intent(in)  :: with_xdmf !< The run writes XDMF files.
   logical                       :: yes       !< Complete.
   type(mesh_object)             :: mesh      !< Field names.
   character(len=:), allocatable :: name      !< A rank's file.
   character(len=:), allocatable :: message   !< Error message.
   integer(hid_kind)             :: h5        !< File identifier.
   integer(I4P)                  :: expected  !< Ranks.
   integer(I4P)                  :: nblocks   !< Blocks.
   integer(I4P)                  :: ios       !< Status.
   integer(I4P)                  :: r         !< Counter.
   logical                       :: whole     !< The XDMF file ends.

   yes = .false.
   expected = most
   if (with_xdmf) then
      call xdmf_ranks(xdmf_of(file), expected, whole)
      if (.not. whole) return
      if (expected == 0_I4P) expected = most
   elseif (alone) then
      return
   endif
   if (ranks < expected) return
   nblocks = 0_I4P
   do r = 0_I4P, expected - 1_I4P
      name = rank_file(file, r)
      if (h5_file_open(name, h5) /= 0_I4P) return
      call count_blocks(h5, name, r == 0_I4P, mesh, nblocks, ios, message)
      if (ios == 0_I4P) call fields_there(h5, mesh, ios)
      if (h5_file_close(h5) /= 0_I4P) return
      if (ios /= 0_I4P) return
   enddo
   yes = nblocks > 0_I4P
   endfunction is_complete

   subroutine fields_there(h5, mesh, iostat)
   !< Check that every block of a file has every field of the mesh.
   integer(hid_kind), intent(in)  :: h5     !< File identifier.
   type(mesh_object), intent(in)  :: mesh   !< Mesh.
   integer(I4P),      intent(out) :: iostat !< 0 if so.
   character(len=:), allocatable  :: names  !< Dataset names.
   integer(I4P), allocatable      :: count_of(:) !< Blocks holding each field.
   integer(I4P)                   :: blocks !< Blocks.
   integer(I4P)                   :: p, q   !< A name.
   integer(I4P)                   :: f      !< Counter.

   iostat = 1_I4P
   if (h5_group_names(h5, '/', names) /= 0_I4P) return
   allocate(count_of(size(mesh%field_names)))
   count_of = 0_I4P
   blocks = 0_I4P
   p = 1_I4P
   do while (next_name(names, p, q))
      if (len(block_of(names(p:q), names)) > 0) blocks = blocks + 1_I4P
      do f = 1_I4P, size(mesh%field_names, kind=I4P)
         if (ends_with(names(p:q), '-'//trim(mesh%field_names(f)))) count_of(f) = count_of(f) + 1_I4P
      enddo
      p = q + 2_I4P
   enddo
   if (all(count_of >= blocks)) iostat = 0_I4P
   endsubroutine fields_there

   subroutine xdmf_ranks(file, ranks, whole)
   !< The ranks whose files an XDMF file names, 0 if it names none, and whether it is whole: its last tag is there.
   character(len=*), intent(in)  :: file  !< File.
   integer(I4P),     intent(out) :: ranks !< Ranks.
   logical,          intent(out) :: whole !< It ends.
   character(len=1024)           :: line  !< A line.
   integer(I4P)                  :: unit  !< Unit.
   integer(I4P)                  :: ios   !< Status.
   integer(I4P)                  :: first, last !< Digits.
   integer(I4P)                  :: r     !< A rank.

   ranks = 0_I4P
   whole = .false.
   open(newunit=unit, file=file, status='old', action='read', iostat=ios)
   if (ios /= 0_I4P) return
   do
      read(unit, '(A)', iostat=ios) line
      if (index(line, '</Xdmf>') > 0 .and. ios <= 0_I4P) whole = .true.
      if (ios /= 0_I4P) exit
      if (index(line, '.h5:') == 0) cycle
      call rank_digits(line(1:index(line, '.h5:') - 1), first, last)
      if (first == 0_I4P) cycle
      read(line(first:last), *, iostat=ios) r
      if (ios == 0_I4P) ranks = max(ranks, r + 1_I4P)
   enddo
   close(unit)
   endsubroutine xdmf_ranks

   pure function rank_file(file, rank) result(name)
   !< The file of `rank` beside `file`, `...-proc<rank>.h5` with the digits of `file`'s; empty if its name has no rank.
   character(len=*), intent(in)  :: file !< A rank's file.
   integer(I4P),     intent(in)  :: rank !< Rank.
   character(len=:), allocatable :: name !< Its file.
   integer(I4P)                  :: first, last !< Digits of the rank.
   character(len=:), allocatable :: digits !< Rank, as text.

   name = ''
   call rank_digits(file, first, last)
   if (first == 0_I4P) return
   digits = int_str(int(rank, I8P))
   if (len(digits) < last - first + 1_I4P) digits = repeat('0', last - first + 1_I4P - len(digits))//digits
   name = file(1:first - 1)//digits//file(last + 1:)
   endfunction rank_file

   pure subroutine rank_digits(file, first, last)
   !< Where the rank is in a file name, `first` 0 if it has none.
   character(len=*), intent(in)  :: file  !< File.
   integer(I4P),     intent(out) :: first !< First digit.
   integer(I4P),     intent(out) :: last  !< Last digit.
   integer(I4P)                  :: k     !< Position of the mark.

   first = 0_I4P
   last = 0_I4P
   k = index(file, RANK_MARK, back=.true.)
   if (k == 0_I4P) return
   first = k + len(RANK_MARK)
   last = first - 1_I4P
   do while (last < len_trim(file))
      if (index('0123456789', file(last + 1:last + 1)) == 0) exit
      last = last + 1_I4P
   enddo
   if (last < first) first = 0_I4P
   endsubroutine rank_digits

   subroutine find_files(file, files, iostat, iomsg)
   !< The files of the checkpoint of `file`: those of all the ranks, or the file alone if its name has no rank. Every rank
   !< must have its file: the ranks are those the XDMF file names (files of more ranks are left from an older run); without
   !< it, those from 0 on, up to the one given at least and with no gap before the next ones.
   character(len=*),                          intent(in)  :: file     !< A file.
   character(len=FILE_NAME_LEN), allocatable, intent(out) :: files(:) !< Files.
   integer(I4P),                              intent(out) :: iostat   !< 0 on success.
   character(len=:), allocatable,             intent(out) :: iomsg    !< Error message.
   integer(I4P), parameter                                :: BEYOND = 64_I4P !< Ranks looked for after a missing one.
   logical                                                :: exists   !< The file exists.
   logical                                                :: whole    !< The XDMF file ends.
   integer(I4P)                                           :: n        !< Files.
   integer(I4P)                                           :: named    !< Ranks the XDMF file names, 0 for none.
   integer(I4P)                                           :: first, last !< Digits of the rank given.
   integer(I4P)                                           :: given    !< Rank given.
   integer(I4P)                                           :: ios      !< Status.
   integer(I4P)                                           :: k        !< Counter.

   iostat = 0_I4P
   iomsg = ''
   allocate(files(0))
   if (len_trim(file) > FILE_NAME_LEN) then
      call fail('the file name is longer than '//int_str(int(FILE_NAME_LEN, I8P))//' characters', iostat, iomsg)
      return
   endif
   inquire(file=trim(file), exist=exists)
   if (.not. exists) then
      call fail(trim(file)//': no such file', iostat, iomsg)
      return
   endif
   n = 0_I4P
   call rank_digits(trim(file), first, last)
   if (first > 0_I4P) then
      given = 0_I4P
      read(file(first:last), *, iostat=ios) given
      if (ios /= 0_I4P) given = 0_I4P
      do
         inquire(file=rank_file(trim(file), n), exist=exists)
         if (.not. exists) exit
         n = n + 1_I4P
      enddo
      call xdmf_ranks(xdmf_of(trim(file)), named, whole)
      if (named > 0_I4P .and. whole) then
         exists = n < named
         n = min(n, named)
      else
         ! a file after the first rank missing: the one given, or one of the next
         exists = given >= n
         do k = n + 1_I4P, n + BEYOND
            if (exists) exit
            inquire(file=rank_file(trim(file), k), exist=exists)
         enddo
      endif
      if (exists) then
         call fail(rank_file(trim(file), n)//': no such file: the checkpoint is incomplete', iostat, iomsg)
         return
      endif
   endif
   deallocate(files)
   allocate(files(max(n, 1_I4P)))
   files(1) = trim(file)
   do k = 1_I4P, n
      files(k) = rank_file(trim(file), k - 1_I4P)
   enddo
   endsubroutine find_files

   subroutine count_blocks(h5, file, first, mesh, nblocks, iostat, iomsg)
   !< Count the blocks of a file; on the `first` one set the names of the fields, those of its first block.
   integer(hid_kind),             intent(in)    :: h5      !< File identifier.
   character(len=*),              intent(in)    :: file    !< File.
   logical,                       intent(in)    :: first   !< First file.
   type(mesh_object),             intent(inout) :: mesh    !< Mesh, its field names set.
   integer(I4P),                  intent(inout) :: nblocks !< Blocks so far.
   integer(I4P),                  intent(out)   :: iostat  !< 0 on success.
   character(len=:), allocatable, intent(out)   :: iomsg   !< Error message.
   character(len=:), allocatable                :: names   !< Dataset names, each ended by a NUL.
   character(len=MESH_NAME_LEN), allocatable    :: fields(:) !< Field names.
   integer(I4P)                                 :: p, q    !< A name.
   integer(I4P)                                 :: here    !< Blocks of this file.
   integer(I4P)                                 :: nfields !< Fields.
   integer(I4P)                                 :: pass    !< Fields counted, then kept.
   character(len=:), allocatable                :: block   !< First block.
   character(len=:), allocatable                :: field   !< A field.

   iostat = 0_I4P
   iomsg = ''
   if (h5_group_names(h5, '/', names) /= 0_I4P) then
      call fail(file//': its datasets cannot be listed', iostat, iomsg)
      return
   endif
   here = 0_I4P
   p = 1_I4P
   block = ''
   do while (next_name(names, p, q))
      if (len(block_of(names(p:q), names)) > 0) then
         here = here + 1_I4P
         if (here == 1_I4P) block = block_of(names(p:q), names)
      endif
      p = q + 2_I4P
   enddo
   nblocks = nblocks + here
   if (.not. first) return
   if (here == 0_I4P) then
      call fail(file//': no blocks in it (no dataset `<block>-origin` or `<block>-x`)', iostat, iomsg)
      return
   endif
   do pass = 1_I4P, 2_I4P
      nfields = 0_I4P
      p = 1_I4P
      do while (next_name(names, p, q))
         field = field_of(names(p:q), block, names)
         if (len(field) > 0) then
            nfields = nfields + 1_I4P
            if (pass == 2_I4P) fields(nfields) = field
         endif
         p = q + 2_I4P
      enddo
      if (pass == 1_I4P) then
         allocate(fields(nfields))
         fields = ''
      endif
   enddo
   if (nfields == 0_I4P) then
      call fail(file//': no fields on the block '//block, iostat, iomsg)
      return
   endif
   call mesh%init(0_I4P, fields)
   endsubroutine count_blocks

   subroutine size_mesh(mesh, nblocks)
   !< Size the mesh, its field names kept.
   type(mesh_object), intent(inout)          :: mesh      !< Mesh.
   integer(I4P),      intent(in)             :: nblocks   !< Blocks.
   character(len=MESH_NAME_LEN), allocatable :: fields(:) !< Field names.

   allocate(fields(size(mesh%field_names)))
   fields = mesh%field_names
   call mesh%init(nblocks, fields)
   endsubroutine size_mesh

   subroutine read_blocks(h5, file, number, ghosts, mesh, b, iostat, iomsg)
   !< Read the geometry of the blocks of a file, the `number`-th of the checkpoint.
   integer(hid_kind),             intent(in)    :: h5          !< File identifier.
   character(len=*),              intent(in)    :: file        !< File.
   integer(I4P),                  intent(in)    :: number      !< Its number.
   integer(I4P),                  intent(in)    :: ghosts(2,3) !< Ghost layers.
   type(mesh_object),             intent(inout) :: mesh        !< Mesh.
   integer(I4P),                  intent(inout) :: b           !< Blocks read so far.
   integer(I4P),                  intent(out)   :: iostat      !< 0 on success.
   character(len=:), allocatable, intent(out)   :: iomsg       !< Error message.
   character(len=:), allocatable                :: names       !< Dataset names.
   character(len=:), allocatable                :: block       !< A block.
   character(len=:), allocatable                :: problem     !< Error of the mesh.
   real(R8P), allocatable                       :: o(:), d(:), x(:), y(:), z(:) !< Geometry.
   integer(I8P), allocatable                    :: it(:)       !< Iteration.
   integer(I4P)                                 :: cells(3)    !< Cells stored.
   integer(I4P)                                 :: p, q        !< A name.
   integer(I4P)                                 :: a           !< Axis.
   logical                                      :: uniform     !< A uniform block.

   iostat = 0_I4P
   iomsg = ''
   if (h5_group_names(h5, '/', names) /= 0_I4P) then
      call fail(file//': its datasets cannot be listed', iostat, iomsg)
      return
   endif
   p = 1_I4P
   do while (next_name(names, p, q))
      block = block_of(names(p:q), names)
      uniform = ends_with(names(p:q), '-origin')
      p = q + 2_I4P
      if (len(block) == 0) cycle
      b = b + 1_I4P
      call block_cells(h5, file, block, mesh, cells, iostat, iomsg)
      if (iostat /= 0_I4P) return
      do a = 1_I4P, 3_I4P
         if (cells(a) - sum(ghosts(:, a)) < 1_I4P) then
            call fail(file//': the block '//block//' has '//int_str(int(cells(a), I8P))//' cells along '// &
                      AXIS_NAME(a)//', no interior with '//int_str(int(sum(ghosts(:, a)), I8P))// &
                      ' ghost layers', iostat, iomsg)
            return
         endif
      enddo
      if (uniform) then
         if (h5_dataset_read(h5, block//'-origin', o) /= 0_I4P .or. h5_dataset_read(h5, block//'-dxdydz', d) /= 0_I4P) &
            call fail(file//': the origin and the spacing of the block '//block//' cannot be read', iostat, iomsg)
         if (iostat /= 0_I4P) return
         if (size(o) /= 3 .or. size(d) /= 3) then
            call fail(file//': the origin and the spacing of the block '//block//' are not three numbers', iostat, iomsg)
            return
         endif
         ! z, y, x in the file, the corner that of the first ghost
         call mesh%set_block(b, block, [o(3) + ghosts(1, 1) * d(3), o(2) + ghosts(1, 2) * d(2), &
                                        o(1) + ghosts(1, 3) * d(1)], [d(3), d(2), d(1)], &
                             cells - ghosts(1, :) - ghosts(2, :), ghosts, iostat=iostat, iomsg=problem)
      else
         if (h5_dataset_read(h5, block//'-x', x) /= 0_I4P .or. h5_dataset_read(h5, block//'-y', y) /= 0_I4P .or. &
             h5_dataset_read(h5, block//'-z', z) /= 0_I4P) &
            call fail(file//': the faces of the block '//block//' cannot be read', iostat, iomsg)
         if (iostat /= 0_I4P) return
         if (size(x) /= cells(1) + 1 .or. size(y) /= cells(2) + 1 .or. size(z) /= cells(3) + 1) then
            call fail(file//': the faces of the block '//block//' do not match its cells', iostat, iomsg)
            return
         endif
         call mesh%set_rectilinear(b, block, x, y, z, ghosts, iostat=iostat, iomsg=problem)
      endif
      if (iostat /= 0_I4P) then
         iomsg = file//': '//problem
         return
      endif
      mesh%blocks(b)%file = number
      mesh%blocks(b)%rank = number - 1_I4P
      if (b == 1_I4P) then
         if (has_name(names, block//'-time_iteration')) then
            if (h5_dataset_read(h5, block//'-time_iteration', it) == 0_I4P) then
               if (size(it) > 0) mesh%iteration = it(1)
            endif
         endif
      endif
   enddo
   endsubroutine read_blocks

   subroutine block_cells(h5, file, block, mesh, cells, iostat, iomsg)
   !< The cells stored of a block: the shape of its fields, all the mesh's and all of one shape.
   integer(hid_kind),             intent(in)  :: h5       !< File identifier.
   character(len=*),              intent(in)  :: file     !< File.
   character(len=*),              intent(in)  :: block    !< Block.
   type(mesh_object),             intent(in)  :: mesh     !< Mesh.
   integer(I4P),                  intent(out) :: cells(3) !< Cells.
   integer(I4P),                  intent(out) :: iostat   !< 0 on success.
   character(len=:), allocatable, intent(out) :: iomsg    !< Error message.
   integer(I8P), allocatable                  :: dims(:)  !< Shape of a dataset.
   integer(I4P)                               :: k        !< Counter.

   iostat = 0_I4P
   iomsg = ''
   cells = 0_I4P
   do k = 1_I4P, size(mesh%field_names, kind=I4P)
      if (h5_dataset_dims(h5, block//'-'//trim(mesh%field_names(k)), dims) /= 0_I4P) then
         call fail(file//': the block '//block//' has no field '//trim(mesh%field_names(k))//' (an incomplete file?)', &
                   iostat, iomsg)
         return
      endif
      if (size(dims) /= 3) then
         call fail(file//': the field '//trim(mesh%field_names(k))//' of the block '//block// &
                   ' has not three dimensions: one value per cell is read', iostat, iomsg)
         return
      endif
      if (k == 1_I4P) cells = int(dims, I4P)
      if (any(int(dims, I4P) /= cells)) then
         call fail(file//': the fields of the block '//block//' have different shapes', iostat, iomsg)
         return
      endif
   enddo
   endsubroutine block_cells

   pure function block_of(name, names) result(block)
   !< The block a dataset name stands for, `<block>-origin`, or `<block>-x` with its y and z; empty for another dataset.
   character(len=*), intent(in)  :: name  !< Dataset.
   character(len=*), intent(in)  :: names !< Every dataset name.
   character(len=:), allocatable :: block !< Block.

   block = ''
   if (ends_with(name, '-origin')) then
      block = name(1:len(name) - len('-origin'))
   elseif (ends_with(name, '-x')) then
      if (.not. has_name(names, name(1:len(name) - 1)//'y')) return
      if (.not. has_name(names, name(1:len(name) - 1)//'z')) return
      if (has_name(names, name(1:len(name) - 1)//'origin')) return
      block = name(1:len(name) - len('-x'))
   endif
   endfunction block_of

   pure function field_of(name, block, names) result(field)
   !< The field of `block` a dataset name stands for, empty for another dataset.
   character(len=*), intent(in)  :: name  !< Dataset.
   character(len=*), intent(in)  :: block !< Block.
   character(len=*), intent(in)  :: names !< Every dataset name.
   character(len=:), allocatable :: field !< Field.

   field = ''
   if (len(name) < len(block) + 2) return
   if (name(1:len(block) + 1) /= block//'-') return
   select case (name(len(block) + 2:))
   case ('origin', 'dxdydz', 'time_iteration')
   case ('x', 'y', 'z')
      if (has_name(names, block//'-origin')) field = name(len(block) + 2:)
   case default
      field = name(len(block) + 2:)
   endselect
   endfunction field_of

   function next_name(names, p, q) result(found)
   !< Whether a name starts at `p` in a list of names each ended by a NUL; `q` its last character.
   character(len=*), intent(in)  :: names !< Names.
   integer(I4P),     intent(in)  :: p     !< First character.
   integer(I4P),     intent(out) :: q     !< Last character.
   logical                       :: found !< A name.

   q = p - 1_I4P
   found = p <= len(names)
   if (found) q = p + index(names(p:), achar(0)) - 2_I4P
   endfunction next_name

   pure function has_name(names, name) result(yes)
   !< Whether `name` is in a list of names each ended by a NUL.
   character(len=*), intent(in) :: names !< Names.
   character(len=*), intent(in) :: name  !< Name.
   logical                      :: yes   !< Found.

   yes = index(achar(0)//names, achar(0)//name//achar(0)) > 0
   endfunction has_name

   pure function ends_with(text, tail) result(yes)
   !< Whether `text` ends with `tail`, after something.
   character(len=*), intent(in) :: text !< Text.
   character(len=*), intent(in) :: tail !< Tail.
   logical                      :: yes  !< It does.

   yes = .false.
   if (len(text) <= len(tail)) return
   yes = text(len(text) - len(tail) + 1:) == tail
   endfunction ends_with

   pure subroutine unpack_values(x, n, v)
   !< The values `x`, i fastest, as an array of shape `n`.
   real(R8P),    intent(in)  :: x(:)     !< Values.
   integer(I4P), intent(in)  :: n(3)     !< Shape.
   real(R8P),    intent(out) :: v(:,:,:) !< Array.
   integer(I8P)              :: first    !< Values before a row.
   integer(I4P)              :: j, k     !< Counters.

   do k = 1_I4P, n(3)
      do j = 1_I4P, n(2)
         first = (int(k - 1_I4P, I8P) * n(2) + j - 1_I4P) * n(1)
         v(:, j, k) = x(first + 1_I8P:first + n(1))
      enddo
   enddo
   endsubroutine unpack_values

   subroutine axes_known(mesh, file, iostat, iomsg)
   !< Null axes not given: an error if an axis has one cell on every block, as a 2D run's third one.
   type(mesh_object),             intent(inout) :: mesh   !< Mesh, no null axes if none can be.
   character(len=*),              intent(in)    :: file   !< File.
   integer(I4P),                  intent(out)   :: iostat !< 0 on success.
   character(len=:), allocatable, intent(out)   :: iomsg  !< Error message.
   logical                                      :: one(3) !< One cell on every block.
   character(len=:), allocatable                :: axes   !< Their names.
   integer(I4P)                                 :: a, b   !< Counters.

   iostat = 0_I4P
   iomsg = ''
   mesh%null_axis = .false.
   one = .true.
   do b = 1_I4P, size(mesh%blocks, kind=I4P)
      one = one .and. mesh%blocks(b)%cells == 1_I4P
   enddo
   if (.not. any(one)) return
   axes = ''
   do a = 1_I4P, 3_I4P
      if (one(a)) axes = axes//AXIS_NAME(a)
   enddo
   call fail(trim(file)//': one cell along '//axes//' on every block, and the file does not say which axes the run does '// &
             'not vary along: give them (`null '//axes//'`)', iostat, iomsg)
   endsubroutine axes_known

   pure function any_touch(mesh) result(yes)
   !< Whether two blocks of the mesh share a part of a face.
   type(mesh_object), intent(in) :: mesh   !< Mesh.
   logical                       :: yes    !< They do.
   real(R8P)                     :: tol(3) !< Round-off.
   real(R8P)                     :: low(3), high(3) !< Common box.
   integer(I4P)                  :: p, q   !< Counters.

   yes = .true.
   do p = 1_I4P, size(mesh%blocks, kind=I4P)
      do q = p + 1_I4P, size(mesh%blocks, kind=I4P)
         tol = 1.0e-3_R8P * min(mesh%blocks(p)%spacing, mesh%blocks(q)%spacing)
         low = max(mesh%blocks(p)%lo, mesh%blocks(q)%lo)
         high = min(mesh%blocks(p)%hi, mesh%blocks(q)%hi)
         if (all(high - low > -tol) .and. count(high - low > tol) == 2) return
      enddo
   enddo
   yes = .false.
   endfunction any_touch

   pure function xdmf_of(file) result(name)
   !< The XDMF file of a checkpoint's file: its name without the rank.
   character(len=*), intent(in)  :: file !< File.
   character(len=:), allocatable :: name !< XDMF file.
   integer(I4P)                  :: k    !< Position.

   k = index(file, RANK_MARK, back=.true.)
   if (k == 0_I4P) k = index(file, '.', back=.true.)
   if (k == 0_I4P) k = len(file) + 1_I4P
   name = file(1:k - 1)//'.xdmf'
   endfunction xdmf_of

   function xdmf_time(file) result(time)
   !< The time of an XDMF file, its first `<Time Value="...">`; NaN if there is none.
   character(len=*), intent(in) :: file !< File.
   real(R8P)                    :: time !< Time.
   character(len=512)           :: line !< A line.
   integer(I4P)                 :: unit !< Unit.
   integer(I4P)                 :: ios  !< Status.
   integer(I4P)                 :: k, q !< Positions.

   time = ieee_value(1.0_R8P, ieee_quiet_nan)
   open(newunit=unit, file=file, status='old', action='read', iostat=ios)
   if (ios /= 0_I4P) return
   do
      read(unit, '(A)', iostat=ios) line
      if (ios /= 0_I4P) exit
      k = index(line, '<Time Value="')
      if (k == 0_I4P) cycle
      k = k + len('<Time Value="')
      q = index(line(k:), '"')
      if (q < 2_I4P) exit
      read(line(k:k + q - 2), *, iostat=ios) time
      if (ios /= 0_I4P) time = ieee_value(1.0_R8P, ieee_quiet_nan)
      exit
   enddo
   close(unit)
   endfunction xdmf_time

   pure subroutine fail(message, iostat, iomsg)
   !< Set an error.
   character(len=*),              intent(in)  :: message !< Message.
   integer(I4P),                  intent(out) :: iostat  !< 1.
   character(len=:), allocatable, intent(out) :: iomsg   !< Message.

   iostat = 1_I4P
   iomsg = message
   endsubroutine fail
endmodule foresight_mesh_xh5f
