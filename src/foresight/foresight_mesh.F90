!< foresight_mesh, block-structured CFD data in memory.
module foresight_mesh
!< foresight_mesh, block-structured CFD data in memory.
!<
!< A `mesh_object` is a set of blocks of cells, as a block-structured (AMR) solver holds them, and the fields at their
!< centres. It is the contract between the data and what foresight does with them (slices, derived fields, values along
!< a line): a solver fills it from its arrays, a file format is an adapter into it (foresight_mesh_xh5f). No drawing, no
!< file and no library here.
!<
!< - A block has `cells` interior cells along x, y, z and `ghosts(1:2, axis)` layers of ghost cells at the low and high
!<   side of each axis. Its fields are given and kept with the ghosts: `values(i, j, k)`, i along x, of shape
!<   `cells + ghosts(1, :) + ghosts(2, :)`. Geometry always refers to the interior: `lo` is the low corner of the first
!<   interior cell.
!< - A uniform block has a `spacing` per axis; a rectilinear one the coordinates of its cell faces (nodes), ghosts
!<   included. A curvilinear block may be declared, not used: the filters refuse it.
!< - Blocks may have different spacings (refinement levels); their interiors do not overlap (`check`). The level is
!<   only kept, nothing is deduced from it.
!< - A null axis is one the run does not vary along (a 2D run): no derivative is taken along it, and its middle layer of
!<   cells stands for the block.
!< - Each call returns `iostat` 0, or 1 with the reason in `iomsg`; nothing is stored then.
use, intrinsic :: ieee_arithmetic, only : ieee_is_finite, ieee_quiet_nan, ieee_value
use foresight_format, only : int_str
use penf, only : I4P, I8P, R8P

implicit none
private
public :: BLOCK_CURVILINEAR, BLOCK_RECTILINEAR, BLOCK_UNIFORM, BLOCK_UNSET
public :: MESH_NAME_LEN
public :: mesh_block
public :: mesh_field
public :: mesh_object

integer(I4P), parameter :: MESH_NAME_LEN     = 128_I4P !< Length of block, field, unit and constant names.
integer(I4P), parameter :: BLOCK_UNSET       = 0_I4P   !< A block not given yet.
integer(I4P), parameter :: BLOCK_UNIFORM     = 1_I4P   !< Constant spacing along each axis.
integer(I4P), parameter :: BLOCK_RECTILINEAR = 2_I4P   !< Coordinates of the cell faces along each axis.
integer(I4P), parameter :: BLOCK_CURVILINEAR = 3_I4P   !< Coordinates of every node: declared, not used.
character(len=1), parameter :: AXIS_NAME(3) = ['x', 'y', 'z'] !< Axis names, for the messages.

type :: mesh_field
   !< The values of a field on a block.
   real(R8P), allocatable :: v(:,:,:) !< Values at the cell centres, ghosts included; unallocated if not loaded.
endtype mesh_field

type :: mesh_block
   !< A block of cells.
   character(len=MESH_NAME_LEN)  :: name = ''            !< Name, unique in the mesh.
   integer(I4P)                  :: kind = BLOCK_UNSET   !< BLOCK_UNIFORM, BLOCK_RECTILINEAR, BLOCK_CURVILINEAR.
   integer(I4P)                  :: cells(3) = 0_I4P     !< Interior cells.
   integer(I4P)                  :: ghosts(2,3) = 0_I4P  !< Ghost layers at the low and high side of each axis.
   real(R8P)                     :: lo(3) = 0.0_R8P      !< Low corner of the interior.
   real(R8P)                     :: hi(3) = 0.0_R8P      !< High corner of the interior.
   real(R8P)                     :: spacing(3) = 0.0_R8P !< Cell sizes (the smallest along an axis if rectilinear).
   real(R8P), allocatable        :: nodes(:,:)           !< Cell faces (face, axis), ghosts included (rectilinear).
   integer(I4P)                  :: level = -1_I4P       !< Refinement level, -1 unknown.
   integer(I4P)                  :: rank = -1_I4P        !< Rank that owns it, -1 unknown.
   integer(I4P)                  :: file = 0_I4P         !< File it is read from, 0 for none (an adapter's use).
   type(mesh_field), allocatable :: fields(:)            !< Fields, as the mesh's `field_names`.
   contains
      procedure, pass(self) :: center !< Coordinate of a cell centre.
      procedure, pass(self) :: middle !< Middle layer of the interior.
      procedure, pass(self) :: stored !< Cells stored, ghosts included.
endtype mesh_block

type :: mesh_object
   !< Blocks of cells and their fields.
   type(mesh_block),             allocatable :: blocks(:)          !< Blocks.
   character(len=MESH_NAME_LEN), allocatable :: field_names(:)     !< Field names.
   character(len=MESH_NAME_LEN), allocatable :: field_units(:)     !< Their units, blank if unknown.
   character(len=MESH_NAME_LEN), allocatable :: constant_names(:)  !< Constants of the run (`gamma`, ...).
   real(R8P),                    allocatable :: constant_values(:) !< Their values.
   logical                                   :: null_axis(3) = .false. !< Axes the run does not vary along.
   real(R8P)                                 :: time = 0.0_R8P     !< Time, NaN if unknown.
   integer(I8P)                              :: iteration = -1_I8P !< Iteration, -1 unknown.
   contains
      procedure, pass(self) :: init            !< Size the mesh: blocks and field names.
      procedure, pass(self) :: set_block       !< Give a uniform block.
      procedure, pass(self) :: set_rectilinear !< Give a rectilinear block.
      procedure, pass(self) :: set_curvilinear !< Declare a curvilinear block.
      procedure, pass(self) :: set_field       !< Give a field on a block.
      procedure, pass(self) :: set_constant    !< Give a constant of the run.
      procedure, pass(self) :: check           !< What is wrong with the mesh.
      procedure, pass(self) :: field_index     !< Index of a field name, 0 if none.
      procedure, pass(self) :: bounds          !< Corners of the box of all the blocks.
      procedure, pass(self) :: names_list      !< The field names in a message.
endtype mesh_object

contains
   pure function center(self, axis, i) result(x)
   !< The coordinate along `axis` of the centre of the stored cell `i` (1 the first one, ghosts included).
   class(mesh_block), intent(in) :: self !< Block.
   integer(I4P),      intent(in) :: axis !< Axis, 1 to 3.
   integer(I4P),      intent(in) :: i    !< Stored cell.
   real(R8P)                     :: x    !< Coordinate.

   if (self%kind == BLOCK_RECTILINEAR) then
      x = 0.5_R8P * (self%nodes(i, axis) + self%nodes(i + 1_I4P, axis))
   else
      x = self%lo(axis) + (real(i - self%ghosts(1, axis), R8P) - 0.5_R8P) * self%spacing(axis)
   endif
   endfunction center

   pure function middle(self, axis) result(i)
   !< The stored cell of the middle layer of the interior along `axis`: what stands for the block along a null axis.
   class(mesh_block), intent(in) :: self !< Block.
   integer(I4P),      intent(in) :: axis !< Axis, 1 to 3.
   integer(I4P)                  :: i    !< Stored cell.

   i = self%ghosts(1, axis) + self%cells(axis) / 2_I4P + 1_I4P
   endfunction middle

   pure function stored(self) result(n)
   !< The cells stored along each axis, ghosts included.
   class(mesh_block), intent(in) :: self !< Block.
   integer(I4P)                  :: n(3) !< Cells.

   n = self%cells + self%ghosts(1, :) + self%ghosts(2, :)
   endfunction stored

   pure subroutine init(self, blocks, fields, units, null_axis, time, iteration)
   !< Size the mesh for `blocks` blocks and the fields named `fields` (blanks trimmed), forgetting what it held.
   class(mesh_object), intent(inout)        :: self         !< Mesh.
   integer(I4P),       intent(in)           :: blocks       !< Number of blocks.
   character(len=*),   intent(in)           :: fields(:)    !< Field names.
   character(len=*),   intent(in), optional :: units(:)     !< Their units.
   logical,            intent(in), optional :: null_axis(3) !< Axes the run does not vary along.
   real(R8P),          intent(in), optional :: time         !< Time.
   integer(I8P),       intent(in), optional :: iteration    !< Iteration.
   integer(I4P)                             :: b, f         !< Counters.

   if (allocated(self%blocks)) deallocate(self%blocks)
   if (allocated(self%field_names)) deallocate(self%field_names)
   if (allocated(self%field_units)) deallocate(self%field_units)
   if (allocated(self%constant_names)) deallocate(self%constant_names)
   if (allocated(self%constant_values)) deallocate(self%constant_values)
   allocate(self%blocks(max(blocks, 0_I4P)))
   allocate(self%field_names(size(fields)))
   allocate(self%field_units(size(fields)))
   allocate(self%constant_names(0))
   allocate(self%constant_values(0))
   do f = 1_I4P, size(fields, kind=I4P)
      self%field_names(f) = adjustl(fields(f))
      self%field_units(f) = ''
      if (present(units)) then
         if (f <= size(units)) self%field_units(f) = adjustl(units(f))
      endif
   enddo
   do b = 1_I4P, size(self%blocks, kind=I4P)
      allocate(self%blocks(b)%fields(size(fields)))
   enddo
   self%null_axis = .false.
   if (present(null_axis)) self%null_axis = null_axis
   self%time = ieee_value(1.0_R8P, ieee_quiet_nan)
   if (present(time)) self%time = time
   self%iteration = -1_I8P
   if (present(iteration)) self%iteration = iteration
   endsubroutine init

   pure subroutine set_block(self, b, name, lo, spacing, cells, ghosts, level, rank, iostat, iomsg)
   !< Give the uniform block `b`: the low corner `lo` of its interior, its cell sizes, its interior cells and its ghost
   !< layers (low and high side of each axis; 0 if absent).
   class(mesh_object),            intent(inout)        :: self        !< Mesh.
   integer(I4P),                  intent(in)           :: b           !< Block.
   character(len=*),              intent(in)           :: name        !< Name.
   real(R8P),                     intent(in)           :: lo(3)       !< Low corner of the interior.
   real(R8P),                     intent(in)           :: spacing(3)  !< Cell sizes.
   integer(I4P),                  intent(in)           :: cells(3)    !< Interior cells.
   integer(I4P),                  intent(in), optional :: ghosts(2,3) !< Ghost layers.
   integer(I4P),                  intent(in), optional :: level       !< Refinement level.
   integer(I4P),                  intent(in), optional :: rank        !< Rank that owns it.
   integer(I4P),                  intent(out)          :: iostat      !< 0 on success.
   character(len=:), allocatable, intent(out)          :: iomsg       !< What is wrong.
   integer(I4P)                                        :: a           !< Axis.

   call self_block(self, b, name, cells, ghosts, iostat, iomsg)
   if (iostat /= 0_I4P) return
   do a = 1_I4P, 3_I4P
      if (.not. (ieee_is_finite(lo(a)) .and. ieee_is_finite(spacing(a)))) then
         call fail('block '//trim(name)//': its corner or its spacing along '//AXIS_NAME(a)//' is not a number', iostat, &
                   iomsg)
         return
      endif
      if (spacing(a) <= 0.0_R8P) then
         call fail('block '//trim(name)//': the spacing along '//AXIS_NAME(a)//' is not positive', iostat, iomsg)
         return
      endif
   enddo
   call start_block(self%blocks(b), BLOCK_UNIFORM, name, cells, ghosts, level, rank)
   self%blocks(b)%lo = lo
   self%blocks(b)%spacing = spacing
   self%blocks(b)%hi = lo + real(cells, R8P) * spacing
   endsubroutine set_block

   pure subroutine set_rectilinear(self, b, name, x, y, z, ghosts, level, rank, iostat, iomsg)
   !< Give the rectilinear block `b` by the coordinates of its cell faces along each axis, ghosts included: `size(x) - 1`
   !< cells along x, of which the ghost layers are the outer ones.
   class(mesh_object),            intent(inout)        :: self        !< Mesh.
   integer(I4P),                  intent(in)           :: b           !< Block.
   character(len=*),              intent(in)           :: name        !< Name.
   real(R8P),                     intent(in)           :: x(:)        !< Faces along x.
   real(R8P),                     intent(in)           :: y(:)        !< Faces along y.
   real(R8P),                     intent(in)           :: z(:)        !< Faces along z.
   integer(I4P),                  intent(in), optional :: ghosts(2,3) !< Ghost layers.
   integer(I4P),                  intent(in), optional :: level       !< Refinement level.
   integer(I4P),                  intent(in), optional :: rank        !< Rank that owns it.
   integer(I4P),                  intent(out)          :: iostat      !< 0 on success.
   character(len=:), allocatable, intent(out)          :: iomsg       !< What is wrong.
   integer(I4P)                                        :: g(2,3)      !< Ghost layers.
   integer(I4P)                                        :: n(3)        !< Faces.
   integer(I4P)                                        :: cells(3)    !< Interior cells.
   integer(I4P)                                        :: a           !< Axis.
   logical                                             :: grows       !< The faces increase.

   g = 0_I4P
   if (present(ghosts)) g = ghosts
   n = [size(x, kind=I4P), size(y, kind=I4P), size(z, kind=I4P)]
   cells = n - 1_I4P - g(1, :) - g(2, :)
   call self_block(self, b, name, cells, ghosts, iostat, iomsg)
   if (iostat /= 0_I4P) return
   do a = 1_I4P, 3_I4P
      select case (a)
      case (1_I4P)
         grows = increasing(x)
      case (2_I4P)
         grows = increasing(y)
      case default
         grows = increasing(z)
      endselect
      if (.not. grows) then
         call fail('block '//trim(name)//': the faces along '//AXIS_NAME(a)//' do not increase', iostat, iomsg)
         return
      endif
   enddo
   call start_block(self%blocks(b), BLOCK_RECTILINEAR, name, cells, ghosts, level, rank)
   associate(block => self%blocks(b))
      allocate(block%nodes(maxval(n), 3))
      block%nodes = 0.0_R8P
      block%nodes(1:n(1), 1) = x
      block%nodes(1:n(2), 2) = y
      block%nodes(1:n(3), 3) = z
      do a = 1_I4P, 3_I4P
         block%lo(a) = block%nodes(1_I4P + g(1, a), a)
         block%hi(a) = block%nodes(n(a) - g(2, a), a)
         block%spacing(a) = minval(block%nodes(2_I4P + g(1, a):n(a) - g(2, a), a) - &
                                   block%nodes(1_I4P + g(1, a):n(a) - g(2, a) - 1_I4P, a))
      enddo
   endassociate
   endsubroutine set_rectilinear

   pure subroutine set_curvilinear(self, b, name, cells, iostat, iomsg)
   !< Declare the curvilinear block `b`: it counts as a block, the filters refuse a mesh holding one.
   class(mesh_object),            intent(inout) :: self     !< Mesh.
   integer(I4P),                  intent(in)    :: b        !< Block.
   character(len=*),              intent(in)    :: name     !< Name.
   integer(I4P),                  intent(in)    :: cells(3) !< Cells.
   integer(I4P),                  intent(out)   :: iostat   !< 0 on success.
   character(len=:), allocatable, intent(out)   :: iomsg    !< What is wrong.

   call self_block(self, b, name, cells, iostat=iostat, iomsg=iomsg)
   if (iostat /= 0_I4P) return
   call start_block(self%blocks(b), BLOCK_CURVILINEAR, name, cells)
   endsubroutine set_curvilinear

   pure subroutine set_field(self, b, name, values, iostat, iomsg)
   !< Give the field `name` on the block `b` (already given), ghosts included.
   class(mesh_object),            intent(inout) :: self          !< Mesh.
   integer(I4P),                  intent(in)    :: b             !< Block.
   character(len=*),              intent(in)    :: name          !< Field.
   real(R8P),                     intent(in)    :: values(:,:,:) !< Values at the cell centres.
   integer(I4P),                  intent(out)   :: iostat        !< 0 on success.
   character(len=:), allocatable, intent(out)   :: iomsg         !< What is wrong.
   integer(I4P)                                 :: f             !< Field.
   integer(I4P)                                 :: n(3)          !< Shape expected.
   integer(I4P)                                 :: m(3)          !< Shape given.

   call in_mesh(self, b, iostat, iomsg)
   if (iostat /= 0_I4P) return
   if (self%blocks(b)%kind == BLOCK_UNSET) then
      call fail('field '//trim(name)//': the block '//int_str(int(b, I8P))//' is not given yet', iostat, iomsg)
      return
   endif
   f = self%field_index(name)
   if (f == 0_I4P) then
      call fail('no field '//trim(name)//' in the mesh: '//self%names_list(), iostat, iomsg)
      return
   endif
   n = self%blocks(b)%stored()
   m = shape(values, kind=I4P)
   if (any(m /= n)) then
      call fail('field '//trim(name)//' on the block '//trim(self%blocks(b)%name)//': shape '//shape_text(m)// &
                ', '//shape_text(n)//' expected (ghosts included)', iostat, iomsg)
      return
   endif
   if (allocated(self%blocks(b)%fields(f)%v)) deallocate(self%blocks(b)%fields(f)%v)
   allocate(self%blocks(b)%fields(f)%v(n(1), n(2), n(3)))
   self%blocks(b)%fields(f)%v = values
   endsubroutine set_field

   pure subroutine set_constant(self, name, value)
   !< Give the constant `name` of the run (`gamma`), which the expressions of derived fields read.
   class(mesh_object), intent(inout)         :: self      !< Mesh.
   character(len=*),   intent(in)            :: name      !< Name.
   real(R8P),          intent(in)            :: value     !< Value.
   character(len=MESH_NAME_LEN), allocatable :: names(:)  !< Names, one more.
   real(R8P), allocatable                    :: values(:) !< Values, one more.
   integer(I4P)                              :: k, n      !< Counters.

   n = 0_I4P
   if (allocated(self%constant_names)) n = size(self%constant_names, kind=I4P)
   do k = 1_I4P, n
      if (self%constant_names(k) == adjustl(name)) then
         self%constant_values(k) = value
         return
      endif
   enddo
   allocate(names(n + 1_I4P))
   allocate(values(n + 1_I4P))
   do k = 1_I4P, n
      names(k) = self%constant_names(k)
      values(k) = self%constant_values(k)
   enddo
   names(n + 1_I4P) = adjustl(name)
   values(n + 1_I4P) = value
   if (allocated(self%constant_names)) deallocate(self%constant_names)
   if (allocated(self%constant_values)) deallocate(self%constant_values)
   allocate(self%constant_names(n + 1_I4P))
   allocate(self%constant_values(n + 1_I4P))
   self%constant_names = names
   self%constant_values = values
   endsubroutine set_constant

   pure subroutine check(self, iostat, iomsg)
   !< Check the mesh as a whole: every block given, no two of one name, no two interiors overlapping.
   class(mesh_object),            intent(in)  :: self     !< Mesh.
   integer(I4P),                  intent(out) :: iostat   !< 0 if sound.
   character(len=:), allocatable, intent(out) :: iomsg    !< What is wrong.
   integer(I4P), allocatable                  :: order(:) !< Blocks by their low x.
   integer(I4P)                               :: i, j, p, q !< Counters.
   real(R8P)                                  :: tol(3)   !< Overlap that is round-off.

   iostat = 0_I4P
   iomsg = ''
   if (.not. allocated(self%blocks)) then
      call fail('the mesh has no blocks', iostat, iomsg)
      return
   endif
   if (size(self%blocks) == 0) then
      call fail('the mesh has no blocks', iostat, iomsg)
      return
   endif
   do i = 1_I4P, size(self%blocks, kind=I4P)
      if (self%blocks(i)%kind == BLOCK_UNSET) then
         call fail('the block '//int_str(int(i, I8P))//' is not given', iostat, iomsg)
         return
      endif
   enddo
   call sort_names(self%blocks, order)
   do i = 2_I4P, size(order, kind=I4P)
      if (self%blocks(order(i))%name == self%blocks(order(i - 1_I4P))%name) then
         call fail('two blocks are named '//trim(self%blocks(order(i))%name), iostat, iomsg)
         return
      endif
   enddo
   call sort_low(self%blocks, order)
   do i = 1_I4P, size(order, kind=I4P)
      p = order(i)
      if (self%blocks(p)%kind == BLOCK_CURVILINEAR) cycle
      do j = i + 1_I4P, size(order, kind=I4P)
         q = order(j)
         if (self%blocks(q)%kind == BLOCK_CURVILINEAR) cycle
         tol = 1.0e-3_R8P * min(self%blocks(p)%spacing, self%blocks(q)%spacing)
         if (self%blocks(q)%lo(1) >= self%blocks(p)%hi(1) - tol(1)) exit ! sorted: no later block reaches p
         if (all(min(self%blocks(p)%hi, self%blocks(q)%hi) - max(self%blocks(p)%lo, self%blocks(q)%lo) > tol)) then
            call fail('the blocks '//trim(self%blocks(p)%name)//' and '//trim(self%blocks(q)%name)//' overlap', iostat, &
                      iomsg)
            return
         endif
      enddo
   enddo
   endsubroutine check

   pure function field_index(self, name) result(f)
   !< The index of the field `name`, 0 if none.
   class(mesh_object), intent(in) :: self !< Mesh.
   character(len=*),   intent(in) :: name !< Field name.
   integer(I4P)                   :: f    !< Index.
   integer(I4P)                   :: k    !< Counter.

   f = 0_I4P
   if (.not. allocated(self%field_names)) return
   do k = 1_I4P, size(self%field_names, kind=I4P)
      if (self%field_names(k) == adjustl(name)) then
         f = k
         return
      endif
   enddo
   endfunction field_index

   pure subroutine bounds(self, lo, hi)
   !< The corners of the box holding the interiors of all the blocks.
   class(mesh_object), intent(in)  :: self  !< Mesh.
   real(R8P),          intent(out) :: lo(3) !< Low corner.
   real(R8P),          intent(out) :: hi(3) !< High corner.
   integer(I4P)                    :: b     !< Counter.

   lo = huge(1.0_R8P)
   hi = -huge(1.0_R8P)
   do b = 1_I4P, size(self%blocks, kind=I4P)
      lo = min(lo, self%blocks(b)%lo)
      hi = max(hi, self%blocks(b)%hi)
   enddo
   endsubroutine bounds

   pure function names_list(self) result(text)
   !< The field names, for a message: `its fields are r, ru, rv`.
   class(mesh_object), intent(in) :: self !< Mesh.
   character(len=:), allocatable  :: text !< List.
   integer(I4P)                   :: k    !< Counter.

   text = 'it has no fields'
   if (.not. allocated(self%field_names)) return
   if (size(self%field_names) == 0) return
   text = 'its fields are '//trim(self%field_names(1))
   do k = 2_I4P, size(self%field_names, kind=I4P)
      text = text//', '//trim(self%field_names(k))
   enddo
   endfunction names_list

   pure subroutine self_block(self, b, name, cells, ghosts, iostat, iomsg)
   !< Check what every kind of block has: its index, its name, its cells and its ghosts.
   class(mesh_object),            intent(in)           :: self        !< Mesh.
   integer(I4P),                  intent(in)           :: b           !< Block.
   character(len=*),              intent(in)           :: name        !< Name.
   integer(I4P),                  intent(in)           :: cells(3)    !< Interior cells.
   integer(I4P),                  intent(in), optional :: ghosts(2,3) !< Ghost layers.
   integer(I4P),                  intent(out)          :: iostat      !< 0 on success.
   character(len=:), allocatable, intent(out)          :: iomsg       !< What is wrong.

   call in_mesh(self, b, iostat, iomsg)
   if (iostat /= 0_I4P) return
   if (len_trim(name) == 0) then
      call fail('the block '//int_str(int(b, I8P))//' has no name', iostat, iomsg)
      return
   endif
   if (len_trim(adjustl(name)) > MESH_NAME_LEN) then
      call fail('the name of the block '//int_str(int(b, I8P))//' is longer than '//int_str(int(MESH_NAME_LEN, I8P))// &
                ' characters', iostat, iomsg)
      return
   endif
   if (present(ghosts)) then
      if (any(ghosts < 0_I4P)) then
         call fail('block '//trim(name)//': negative ghost layers', iostat, iomsg)
         return
      endif
   endif
   if (any(cells < 1_I4P)) then
      call fail('block '//trim(name)//': no interior cells ('//shape_text(cells)//')', iostat, iomsg)
      return
   endif
   endsubroutine self_block

   pure subroutine in_mesh(self, b, iostat, iomsg)
   !< Check the index of a block.
   class(mesh_object),            intent(in)  :: self   !< Mesh.
   integer(I4P),                  intent(in)  :: b      !< Block.
   integer(I4P),                  intent(out) :: iostat !< 0 on success.
   character(len=:), allocatable, intent(out) :: iomsg  !< What is wrong.
   integer(I4P)                               :: n      !< Blocks.

   iostat = 0_I4P
   iomsg = ''
   n = 0_I4P
   if (allocated(self%blocks)) n = size(self%blocks, kind=I4P)
   if (b < 1_I4P .or. b > n) call fail('no block '//int_str(int(b, I8P))//' in a mesh of '//int_str(int(n, I8P)), iostat, &
                                       iomsg)
   endsubroutine in_mesh

   pure subroutine start_block(block, kind, name, cells, ghosts, level, rank)
   !< Set what every kind of block has, its fields forgotten.
   type(mesh_block), intent(inout)        :: block       !< Block.
   integer(I4P),     intent(in)           :: kind        !< Kind.
   character(len=*), intent(in)           :: name        !< Name.
   integer(I4P),     intent(in)           :: cells(3)    !< Interior cells.
   integer(I4P),     intent(in), optional :: ghosts(2,3) !< Ghost layers.
   integer(I4P),     intent(in), optional :: level       !< Refinement level.
   integer(I4P),     intent(in), optional :: rank        !< Rank.
   integer(I4P)                           :: f           !< Counter.

   block%kind = kind
   block%name = adjustl(name)
   block%cells = cells
   block%ghosts = 0_I4P
   if (present(ghosts)) block%ghosts = ghosts
   block%level = -1_I4P
   if (present(level)) block%level = level
   block%rank = -1_I4P
   if (present(rank)) block%rank = rank
   if (allocated(block%nodes)) deallocate(block%nodes)
   do f = 1_I4P, size(block%fields, kind=I4P)
      if (allocated(block%fields(f)%v)) deallocate(block%fields(f)%v)
   enddo
   endsubroutine start_block

   pure function increasing(x) result(yes)
   !< Whether `x` is strictly increasing and finite.
   real(R8P), intent(in) :: x(:) !< Values.
   logical               :: yes  !< Increasing.
   integer(I4P)          :: i    !< Counter.

   yes = .false.
   do i = 1_I4P, size(x, kind=I4P)
      if (.not. ieee_is_finite(x(i))) return
      if (i > 1_I4P) then
         if (x(i) <= x(i - 1_I4P)) return
      endif
   enddo
   yes = .true.
   endfunction increasing

   pure function shape_text(n) result(text)
   !< A shape as `32 x 16 x 1`.
   integer(I4P), intent(in)      :: n(3) !< Shape.
   character(len=:), allocatable :: text !< Text.

   text = int_str(int(n(1), I8P))//' x '//int_str(int(n(2), I8P))//' x '//int_str(int(n(3), I8P))
   endfunction shape_text

   pure subroutine sort_names(blocks, order)
   !< The blocks in the order of their names (a heap sort).
   type(mesh_block),          intent(in)  :: blocks(:) !< Blocks.
   integer(I4P), allocatable, intent(out) :: order(:)  !< Their indexes, sorted.
   integer(I4P)                           :: i, n, t   !< Counters.

   n = size(blocks, kind=I4P)
   allocate(order(n))
   do i = 1_I4P, n
      order(i) = i
   enddo
   do i = n / 2_I4P, 1_I4P, -1_I4P
      call sift(blocks, order, i, n, .true.)
   enddo
   do i = n, 2_I4P, -1_I4P
      t = order(1)
      order(1) = order(i)
      order(i) = t
      call sift(blocks, order, 1_I4P, i - 1_I4P, .true.)
   enddo
   endsubroutine sort_names

   pure subroutine sort_low(blocks, order)
   !< The blocks in the order of their low x (a heap sort).
   type(mesh_block),          intent(in)  :: blocks(:) !< Blocks.
   integer(I4P), allocatable, intent(out) :: order(:)  !< Their indexes, sorted.
   integer(I4P)                           :: i, n, t   !< Counters.

   n = size(blocks, kind=I4P)
   allocate(order(n))
   do i = 1_I4P, n
      order(i) = i
   enddo
   do i = n / 2_I4P, 1_I4P, -1_I4P
      call sift(blocks, order, i, n, .false.)
   enddo
   do i = n, 2_I4P, -1_I4P
      t = order(1)
      order(1) = order(i)
      order(i) = t
      call sift(blocks, order, 1_I4P, i - 1_I4P, .false.)
   enddo
   endsubroutine sort_low

   pure subroutine sift(blocks, order, first, last, by_name)
   !< Sift the element `first` of the heap `order(1:last)` down to its place.
   type(mesh_block), intent(in)    :: blocks(:) !< Blocks.
   integer(I4P),     intent(inout) :: order(:)  !< Heap.
   integer(I4P),     intent(in)    :: first     !< Element.
   integer(I4P),     intent(in)    :: last      !< Heap size.
   logical,          intent(in)    :: by_name   !< Ordered by name, else by low x.
   integer(I4P)                    :: i, j, t   !< Counters.
   logical                         :: less      !< Order of two blocks.

   i = first
   do
      j = 2_I4P * i
      if (j > last) exit
      if (j < last) then
         if (by_name) then
            less = blocks(order(j))%name < blocks(order(j + 1_I4P))%name
         else
            less = blocks(order(j))%lo(1) < blocks(order(j + 1_I4P))%lo(1)
         endif
         if (less) j = j + 1_I4P
      endif
      if (by_name) then
         less = blocks(order(i))%name < blocks(order(j))%name
      else
         less = blocks(order(i))%lo(1) < blocks(order(j))%lo(1)
      endif
      if (.not. less) exit
      t = order(i)
      order(i) = order(j)
      order(j) = t
      i = j
   enddo
   endsubroutine sift

   pure subroutine fail(message, iostat, iomsg)
   !< Set an error.
   character(len=*),              intent(in)  :: message !< Message.
   integer(I4P),                  intent(out) :: iostat  !< 1.
   character(len=:), allocatable, intent(out) :: iomsg   !< Message.

   iostat = 1_I4P
   iomsg = message
   endsubroutine fail
endmodule foresight_mesh
