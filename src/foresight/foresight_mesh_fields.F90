!< foresight_mesh_fields, fields computed from those of a mesh.
module foresight_mesh_fields
!< foresight_mesh_fields, fields computed from those of a mesh.
!<
!< A `field_expression` is an expression of gnuplot's language (foresight_expression) whose variables are the fields of a
!< mesh and its constants, `(gamma-1)*(rE-0.5*(ru**2+rv**2)/r)`, evaluated cell by cell; with `symbols`, the user's
!< variables and functions too (a field wins over a constant, a constant over a variable). Five operators read the
!< neighbours of a cell, of any expression: `grad(f)` the magnitude of the gradient, `ddx(f)`, `ddy(f)`, `ddz(f)` the
!< derivatives along an axis, `laplacian(f)`. They may be nested.
!<
!< Derivatives are second order central differences, along the axes the run varies along. They use the ghost layers: each
!< operator leaves one layer less with a value. On a block without ghosts left the differences at its faces are one-sided
!< (`one_sided` then tells): second order for the first derivatives, first order for the laplacian.
!<
!< `slice_field` gives such a field on a plane, `line_field` along a line.
use, intrinsic :: ieee_arithmetic, only : ieee_quiet_nan, ieee_value
use foresight_expression, only : expression_host, expression_object, symbols_object
use foresight_format, only : int_str
use foresight_mesh, only : BLOCK_RECTILINEAR, MESH_NAME_LEN, mesh_block, mesh_object
use foresight_mesh_slice, only : mesh_line, mesh_plane
use penf, only : I4P, I8P, R8P

implicit none
private
public :: field_expression
public :: line_field
public :: paint_plane
public :: sample_line
public :: slice_field

integer(I4P),     parameter :: OP_GRAD = 1_I4P      !< `grad`.
integer(I4P),     parameter :: OP_DDX = 2_I4P       !< `ddx`, and the next ones `ddy`, `ddz`.
integer(I4P),     parameter :: OP_LAPLACIAN = 5_I4P !< `laplacian`.
character(len=9), parameter :: OPERATORS(5) = [character(len=9) :: 'grad', 'ddx', 'ddy', 'ddz', 'laplacian'] !< Names.
character(len=*), parameter :: COMPUTED = 'mesh_operand_' !< Name of an operator's value in the expression around it.
character(len=*), parameter :: LETTERS = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ_' !< First of a name.
character(len=*), parameter :: NAME_CHARS = LETTERS//'0123456789' !< Characters of a name.

type :: operator_object
   !< An operator of the expression.
   integer(I4P)            :: op = 0_I4P !< OP_GRAD, ...
   type(expression_object) :: operand    !< What it is applied to.
endtype operator_object

type :: field_expression
   !< A compiled field.
   integer(I4P)                       :: plain = 0_I4P     !< The field itself, if the text is its name.
   type(expression_object)            :: expression        !< Expression, its operators replaced by their values.
   type(operator_object), allocatable :: operators(:)      !< Operators, an inner one before the outer ones.
   integer(I4P)                       :: fields = 0_I4P    !< Fields of the mesh: the columns after them are the operators'.
   logical                            :: one_sided = .false. !< A one-sided difference was taken.
   contains
      procedure, pass(self) :: compile  !< Compile the text of a field.
      procedure, pass(self) :: needs    !< Fields of the mesh it reads.
      procedure, pass(self) :: on_block !< Its values on a block.
endtype field_expression

contains
   subroutine compile(self, text, mesh, iostat, iomsg, symbols, degrees)
   !< Compile `text` for the fields of `mesh`.
   class(field_expression),       intent(inout)        :: self    !< Field.
   character(len=*),              intent(in)           :: text    !< Text.
   type(mesh_object),             intent(in)           :: mesh    !< Mesh.
   integer(I4P),                  intent(out)          :: iostat  !< 0 on success.
   character(len=:), allocatable, intent(out)          :: iomsg   !< Error message.
   type(symbols_object),          intent(in), optional :: symbols !< User variables and functions.
   logical,                       intent(in), optional :: degrees !< Angles in degrees.
   type(symbols_object)                                :: known   !< Those and the constants of the mesh.
   character(len=:), allocatable                       :: rest    !< Text, its operators replaced.
   character(len=:), allocatable                       :: names   !< Columns of the expressions.
   character(len=:), allocatable                       :: name    !< A name.
   integer(I4P)                                        :: op      !< Operator.
   integer(I4P)                                        :: first   !< Its first character.
   integer(I4P)                                        :: open, close !< Its parentheses.
   integer(I4P)                                        :: n       !< Operators.
   integer(I4P)                                        :: k       !< Counter.

   iostat = 0_I4P
   iomsg = ''
   self%one_sided = .false.
   self%fields = size(mesh%field_names, kind=I4P)
   if (allocated(self%operators)) deallocate(self%operators)
   self%plain = mesh%field_index(text)
   if (self%plain > 0_I4P) then
      allocate(self%operators(0))
      return
   endif
   if (len_trim(text) == 0) then
      call fail('no field asked for: '//mesh%names_list(), iostat, iomsg)
      return
   endif
   if (present(symbols)) known = symbols
   do k = 1_I4P, size(mesh%constant_names, kind=I4P)
      call known%set_value(trim(mesh%constant_names(k)), mesh%constant_values(k), .false.)
   enddo
   names = ''
   do k = 1_I4P, self%fields
      ! a field whose name is not one in an expression (`rho-u`) is read by its name alone
      name = trim(mesh%field_names(k))
      if (.not. is_name(name)) name = 'mesh_field_'//int_str(int(k, I8P))
      names = names//name//' '
   enddo
   ! the operators, the last one of the text first: it holds no other
   rest = text
   n = 0_I4P
   do
      call last_operator(rest, op, first, open, close)
      if (op == 0_I4P) exit
      if (close == 0_I4P) then
         call fail('unbalanced parentheses in '//trim(text), iostat, iomsg)
         return
      endif
      n = n + 1_I4P
      rest = rest(1:first - 1)//COMPUTED//int_str(int(n, I8P))//rest(close + 1:)
   enddo
   allocate(self%operators(n))
   rest = text
   do k = 1_I4P, n
      call last_operator(rest, op, first, open, close)
      self%operators(k)%op = op
      call self%operators(k)%operand%compile(rest(open + 1:close - 1), iostat, iomsg, symbols=known, sampled=trim(names), &
                                             degrees=degrees)
      if (iostat /= 0_I4P) then
         iomsg = iomsg//' ('//mesh%names_list()//')'
         return
      endif
      names = names//COMPUTED//int_str(int(k, I8P))//' '
      rest = rest(1:first - 1)//COMPUTED//int_str(int(k, I8P))//rest(close + 1:)
   enddo
   call self%expression%compile(rest, iostat, iomsg, symbols=known, sampled=trim(names), degrees=degrees)
   if (iostat /= 0_I4P) iomsg = iomsg//' ('//mesh%names_list()//')'
   endsubroutine compile

   pure function needs(self) result(fields)
   !< The fields of the mesh the expression reads, their indexes.
   class(field_expression), intent(in) :: self      !< Field.
   integer(I4P), allocatable           :: fields(:) !< Indexes.
   logical                             :: read(self%fields) !< Read.
   integer(I4P)                        :: f, k, n   !< Counters.

   read = .false.
   if (self%plain > 0_I4P) then
      read(self%plain) = .true.
   else
      do f = 1_I4P, self%fields
         read(f) = self%expression%reads_column(f)
         do k = 1_I4P, size(self%operators, kind=I4P)
            read(f) = read(f) .or. self%operators(k)%operand%reads_column(f)
         enddo
      enddo
   endif
   allocate(fields(count(read)))
   n = 0_I4P
   do f = 1_I4P, self%fields
      if (.not. read(f)) cycle
      n = n + 1_I4P
      fields(n) = f
   enddo
   endfunction needs

   subroutine on_block(self, mesh, b, window, v, layers, iostat, iomsg, host)
   !< The values of the field on the cells stored of the block `b`, computed in the cells of `window` (NaN elsewhere) and
   !< in the `layers` ghost layers where they can be.
   class(field_expression),       intent(inout)           :: self        !< Field.
   type(mesh_object),             intent(in)              :: mesh        !< Mesh, the fields needed in memory.
   integer(I4P),                  intent(in)              :: b           !< Block.
   integer(I4P),                  intent(in)              :: window(2,3) !< First and last cell wanted along each axis.
   real(R8P), allocatable,        intent(out)             :: v(:,:,:)    !< Values.
   integer(I4P),                  intent(out)             :: layers(2,3) !< Ghost layers with values.
   integer(I4P),                  intent(out)             :: iostat      !< 0 on success.
   character(len=:), allocatable, intent(out)             :: iomsg       !< Error message.
   class(expression_host),        intent(inout), optional :: host        !< Interpreter, for function blocks.
   real(R8P),    allocatable                              :: columns(:,:,:,:) !< Values of the operators (cell, operator).
   real(R8P),    allocatable                              :: operand(:,:,:) !< Values of an operand.
   integer(I4P), allocatable                              :: depth(:,:,:) !< Ghost layers with values of each column.
   integer(I4P), allocatable                              :: fields(:)   !< Fields needed.
   integer(I4P)                                           :: wide(2,3)   !< Window of the operands.
   integer(I4P)                                           :: n(3)        !< Cells stored.
   integer(I4P)                                           :: k           !< Counter.

   iostat = 0_I4P
   iomsg = ''
   n = mesh%blocks(b)%stored()
   fields = self%needs()
   do k = 1_I4P, size(fields, kind=I4P)
      if (.not. allocated(mesh%blocks(b)%fields(fields(k))%v)) then
         call fail('the field '//trim(mesh%field_names(fields(k)))//' of the block '//trim(mesh%blocks(b)%name)// &
                   ' is not in memory', iostat, iomsg)
         return
      endif
   enddo
   if (self%plain > 0_I4P) then
      v = mesh%blocks(b)%fields(self%plain)%v
      layers = mesh%blocks(b)%ghosts
      return
   endif
   allocate(columns(n(1), n(2), n(3), size(self%operators)))
   allocate(depth(2, 3, self%fields + size(self%operators, kind=I4P)))
   do k = 1_I4P, self%fields
      depth(:, :, k) = mesh%blocks(b)%ghosts
   enddo
   ! each operator around another reads one cell more on each side
   do k = 1_I4P, size(self%operators, kind=I4P)
      wide(1, :) = max(1_I4P, window(1, :) - size(self%operators, kind=I4P))
      wide(2, :) = min(n, window(2, :) + size(self%operators, kind=I4P))
      call evaluate_cells(self%operators(k)%operand, mesh%blocks(b), self%fields, columns, depth, k - 1_I4P, wide, operand, &
                          layers, host)
      call differences(self%operators(k)%op, mesh%blocks(b), mesh%null_axis, operand, layers, wide, columns(:, :, :, k), &
                       depth(:, :, self%fields + k), self%one_sided)
   enddo
   call evaluate_cells(self%expression, mesh%blocks(b), self%fields, columns, depth, size(self%operators, kind=I4P), &
                       window, v, layers, host)
   endsubroutine on_block

   subroutine evaluate_cells(expression, block, fields, columns, depth, computed_columns, window, v, layers, host)
   !< The values of an expression on the cells of a block inside `window` and where every column it reads has a value.
   type(expression_object), intent(in)              :: expression       !< Expression.
   type(mesh_block),        intent(in)              :: block            !< Block.
   integer(I4P),            intent(in)              :: fields           !< Fields, its first columns.
   real(R8P),               intent(in)              :: columns(:,:,:,:) !< Values of the operators, the next columns.
   integer(I4P),            intent(in)              :: depth(:,:,:)     !< Ghost layers with values of each column.
   integer(I4P),            intent(in)              :: computed_columns !< Operators computed so far.
   integer(I4P),            intent(in)              :: window(2,3)      !< Cells wanted.
   real(R8P), allocatable,  intent(out)             :: v(:,:,:)         !< Values.
   integer(I4P),            intent(out)             :: layers(2,3)      !< Ghost layers with values.
   class(expression_host),  intent(inout), optional :: host             !< Interpreter.
   real(R8P)                                        :: row(fields + computed_columns) !< Columns of a cell.
   logical                                          :: used(fields + computed_columns) !< Columns read.
   integer(I4P)                                     :: first(3), last(3) !< Cells.
   integer(I4P)                                     :: n(3)             !< Cells stored.
   integer(I4P)                                     :: i, j, k, c       !< Counters.

   n = block%stored()
   allocate(v(n(1), n(2), n(3)))
   v = ieee_value(1.0_R8P, ieee_quiet_nan)
   layers = block%ghosts
   do c = 1_I4P, size(used, kind=I4P)
      used(c) = expression%reads_column(c)
      if (used(c)) layers = min(layers, depth(:, :, c))
   enddo
   first = max(window(1, :), block%ghosts(1, :) + 1_I4P - layers(1, :))
   last = min(window(2, :), block%ghosts(1, :) + block%cells + layers(2, :))
   row = ieee_value(1.0_R8P, ieee_quiet_nan)
   do k = first(3), last(3)
      do j = first(2), last(2)
         do i = first(1), last(1)
            do c = 1_I4P, fields
               if (used(c)) row(c) = block%fields(c)%v(i, j, k)
            enddo
            do c = fields + 1_I4P, fields + computed_columns
               if (used(c)) row(c) = columns(i, j, k, c - fields)
            enddo
            v(i, j, k) = expression%evaluate(row, 0_I4P, host=host)
         enddo
      enddo
   enddo
   endsubroutine evaluate_cells

   pure subroutine differences(op, block, null_axis, f, layers, window, d, left, one_sided)
   !< An operator applied to the values `f` of a block, which have `layers` ghost layers.
   integer(I4P),     intent(in)    :: op           !< Operator.
   type(mesh_block), intent(in)    :: block        !< Block.
   logical,          intent(in)    :: null_axis(3) !< Axes the run does not vary along.
   real(R8P),        intent(in)    :: f(:,:,:)     !< Values.
   integer(I4P),     intent(in)    :: layers(2,3)  !< Their ghost layers.
   integer(I4P),     intent(in)    :: window(2,3)  !< Cells where `f` is computed.
   real(R8P),        intent(out)   :: d(:,:,:)     !< Result, NaN where it cannot be.
   integer(I4P),     intent(out)   :: left(2,3)    !< Its ghost layers.
   logical,          intent(inout) :: one_sided    !< Set if a difference is one-sided.
   integer(I4P)                    :: low(3), high(3) !< Cells with a value of `f`.
   integer(I4P)                    :: first(3), last(3) !< Cells computed.
   integer(I4P)                    :: order        !< Order of the derivatives, 1 or 2.
   integer(I4P)                    :: s(3)         !< Cells of a stencil.
   real(R8P)                       :: w(3)         !< Its weights.
   real(R8P)                       :: t            !< A derivative.
   real(R8P), allocatable          :: sum_of(:,:,:) !< Sum over the axes.
   integer(I4P)                    :: i, j, k, a, m !< Counters.

   d = ieee_value(1.0_R8P, ieee_quiet_nan)
   left = layers
   do a = 1_I4P, 3_I4P
      if (.not. null_axis(a)) left(:, a) = max(layers(:, a) - 1_I4P, 0_I4P)
   enddo
   low = max(window(1, :), block%ghosts(1, :) + 1_I4P - layers(1, :))
   high = min(window(2, :), block%ghosts(1, :) + block%cells + layers(2, :))
   first = max(window(1, :), block%ghosts(1, :) + 1_I4P - left(1, :))
   last = min(window(2, :), block%ghosts(1, :) + block%cells + left(2, :))
   order = merge(2_I4P, 1_I4P, op == OP_LAPLACIAN)
   allocate(sum_of(size(f, 1), size(f, 2), size(f, 3)))
   sum_of = 0.0_R8P
   do a = 1_I4P, 3_I4P
      if (op >= OP_DDX .and. op < OP_LAPLACIAN .and. a /= op - OP_DDX + 1_I4P) cycle
      if (null_axis(a)) cycle
      do m = first(a), last(a)
         call stencil(block, a, m, low(a), high(a), order, s, w)
         ! at a face of the block, not at the edge of the window (a cell nobody reads)
         if (m - 1_I4P < block%ghosts(1, a) + 1_I4P - layers(1, a) .or. &
             m + 1_I4P > block%ghosts(1, a) + block%cells(a) + layers(2, a)) one_sided = .true.
         select case (a)
         case (1_I4P)
            do k = first(3), last(3)
               do j = first(2), last(2)
                  t = w(1) * f(s(1), j, k) + w(2) * f(s(2), j, k) + w(3) * f(s(3), j, k)
                  sum_of(m, j, k) = sum_of(m, j, k) + merge(t**2, t, op == OP_GRAD)
               enddo
            enddo
         case (2_I4P)
            do k = first(3), last(3)
               do i = first(1), last(1)
                  t = w(1) * f(i, s(1), k) + w(2) * f(i, s(2), k) + w(3) * f(i, s(3), k)
                  sum_of(i, m, k) = sum_of(i, m, k) + merge(t**2, t, op == OP_GRAD)
               enddo
            enddo
         case default
            do j = first(2), last(2)
               do i = first(1), last(1)
                  t = w(1) * f(i, j, s(1)) + w(2) * f(i, j, s(2)) + w(3) * f(i, j, s(3))
                  sum_of(i, j, m) = sum_of(i, j, m) + merge(t**2, t, op == OP_GRAD)
               enddo
            enddo
         endselect
      enddo
   enddo
   do k = first(3), last(3)
      do j = first(2), last(2)
         do i = first(1), last(1)
            if (op == OP_GRAD) then
               d(i, j, k) = sqrt(sum_of(i, j, k))
            else
               d(i, j, k) = sum_of(i, j, k)
            endif
         enddo
      enddo
   enddo
   endsubroutine differences

   pure subroutine stencil(block, axis, m, low, high, order, s, w)
   !< The three cells and weights of the derivative of `order` 1 or 2 at the centre of the cell `m` along `axis`, among
   !< the cells `low` to `high`: centred, or one-sided at an end. With two cells the first derivative is their
   !< difference; NaN where there are too few.
   type(mesh_block), intent(in)  :: block  !< Block.
   integer(I4P),     intent(in)  :: axis   !< Axis.
   integer(I4P),     intent(in)  :: m      !< Cell.
   integer(I4P),     intent(in)  :: low    !< First cell with a value.
   integer(I4P),     intent(in)  :: high   !< Last one.
   integer(I4P),     intent(in)  :: order  !< Order of the derivative.
   integer(I4P),     intent(out) :: s(3)   !< Cells.
   real(R8P),        intent(out) :: w(3)   !< Weights.
   logical                       :: sided  !< One-sided.
   real(R8P)                     :: h      !< Spacing.
   real(R8P)                     :: x(3)   !< Centres, from the cell's.
   integer(I4P)                  :: k      !< Counter.

   sided = m - 1_I4P < low .or. m + 1_I4P > high
   h = block%spacing(axis)
   if (.not. sided .and. block%kind /= BLOCK_RECTILINEAR) then
      s = [m - 1_I4P, m, m + 1_I4P]
      if (order == 1_I4P) then
         w = [-1.0_R8P, 0.0_R8P, 1.0_R8P] / (2.0_R8P * h)
      else
         w = [1.0_R8P, -2.0_R8P, 1.0_R8P] / h**2
      endif
      return
   endif
   if (high - low < 2_I4P) then
      ! two cells, or one
      s = m
      w = ieee_value(1.0_R8P, ieee_quiet_nan)
      if (high == low .or. order == 2_I4P) return
      s = [low, high, m]
      w = [-1.0_R8P, 1.0_R8P, 0.0_R8P] / (block%center(axis, high) - block%center(axis, low))
      return
   endif
   k = min(max(m - 1_I4P, low), high - 2_I4P)
   s = [k, k + 1_I4P, k + 2_I4P]
   do k = 1_I4P, 3_I4P
      x(k) = block%center(axis, s(k)) - block%center(axis, m)
   enddo
   ! the derivatives at 0 of the parabola through the three points
   if (order == 1_I4P) then
      w(1) = -(x(2) + x(3)) / ((x(1) - x(2)) * (x(1) - x(3)))
      w(2) = -(x(1) + x(3)) / ((x(2) - x(1)) * (x(2) - x(3)))
      w(3) = -(x(1) + x(2)) / ((x(3) - x(1)) * (x(3) - x(2)))
   else
      w(1) = 2.0_R8P / ((x(1) - x(2)) * (x(1) - x(3)))
      w(2) = 2.0_R8P / ((x(2) - x(1)) * (x(2) - x(3)))
      w(3) = 2.0_R8P / ((x(3) - x(1)) * (x(3) - x(2)))
   endif
   endsubroutine stencil

   subroutine slice_field(mesh, field, plane, normal, position, points, iostat, iomsg)
   !< The values on a plane of a field in memory, or of an expression of fields.
   type(mesh_object),             intent(in)           :: mesh       !< Mesh.
   character(len=*),              intent(in)           :: field      !< Field or expression.
   type(mesh_plane),              intent(inout)        :: plane      !< Plane, its values.
   integer(I4P),                  intent(in), optional :: normal     !< Axis normal to it.
   real(R8P),                     intent(in), optional :: position   !< Position along it.
   integer(I4P),                  intent(in), optional :: points     !< Most points along an axis.
   integer(I4P),                  intent(out)          :: iostat     !< 0 on success.
   character(len=:), allocatable, intent(out)          :: iomsg      !< What is wrong.
   type(field_expression)                              :: expression !< Compiled field.

   call plane%plan(mesh, normal, position, points, iostat, iomsg)
   if (iostat /= 0_I4P) return
   call expression%compile(field, mesh, iostat, iomsg)
   if (iostat /= 0_I4P) return
   call paint_plane(mesh, expression, plane, iostat, iomsg)
   endsubroutine slice_field

   subroutine line_field(mesh, field, line, from, to, points, iostat, iomsg)
   !< The values along a line of a field in memory, or of an expression of fields.
   type(mesh_object),             intent(in)           :: mesh       !< Mesh.
   character(len=*),              intent(in)           :: field      !< Field or expression.
   type(mesh_line),               intent(inout)        :: line       !< Line, its values.
   real(R8P),                     intent(in)           :: from(3)    !< First point.
   real(R8P),                     intent(in)           :: to(3)      !< Last point.
   integer(I4P),                  intent(in), optional :: points     !< Points.
   integer(I4P),                  intent(out)          :: iostat     !< 0 on success.
   character(len=:), allocatable, intent(out)          :: iomsg      !< What is wrong.
   type(field_expression)                              :: expression !< Compiled field.

   call line%plan(mesh, from, to, points, iostat, iomsg)
   if (iostat /= 0_I4P) return
   call expression%compile(field, mesh, iostat, iomsg)
   if (iostat /= 0_I4P) return
   call sample_line(mesh, expression, line, iostat, iomsg)
   endsubroutine line_field

   subroutine sample_line(mesh, expression, line, iostat, iomsg, host)
   !< The values of a compiled field along a line already planned, the fields it needs in memory on the blocks crossed.
   type(mesh_object),             intent(in)              :: mesh       !< Mesh.
   type(field_expression),        intent(inout)           :: expression !< Field.
   type(mesh_line),               intent(inout)           :: line       !< Line.
   integer(I4P),                  intent(out)             :: iostat     !< 0 on success.
   character(len=:), allocatable, intent(out)             :: iomsg      !< Error message.
   class(expression_host),        intent(inout), optional :: host       !< Interpreter, for function blocks.
   real(R8P), allocatable                                 :: v(:,:,:)   !< Values on a block.
   integer(I4P)                                           :: layers(2,3) !< Their ghost layers.
   integer(I4P)                                           :: b          !< Counter.

   iostat = 0_I4P
   iomsg = ''
   do b = 1_I4P, size(mesh%blocks, kind=I4P)
      if (.not. line%cut(b)) cycle
      call expression%on_block(mesh, b, line%window(mesh%blocks(b), b), v, layers, iostat, iomsg, host)
      if (iostat /= 0_I4P) return
      call line%paint(mesh%blocks(b), b, v, layers)
   enddo
   endsubroutine sample_line

   subroutine paint_plane(mesh, expression, plane, iostat, iomsg, host)
   !< The values of a compiled field on a plane already planned, the fields it needs in memory on the blocks cut.
   type(mesh_object),             intent(in)              :: mesh       !< Mesh.
   type(field_expression),        intent(inout)           :: expression !< Field.
   type(mesh_plane),              intent(inout)           :: plane      !< Plane.
   integer(I4P),                  intent(out)             :: iostat     !< 0 on success.
   character(len=:), allocatable, intent(out)             :: iomsg      !< Error message.
   class(expression_host),        intent(inout), optional :: host       !< Interpreter, for function blocks.
   real(R8P), allocatable                                 :: v(:,:,:)   !< Values on a block.
   integer(I4P)                                           :: layers(2,3) !< Their ghost layers.
   integer(I4P)                                           :: b          !< Counter.
   integer(I4P)                                           :: pass       !< The blocks only touched first.

   iostat = 0_I4P
   iomsg = ''
   do pass = 1_I4P, 2_I4P
      do b = 1_I4P, size(mesh%blocks, kind=I4P)
         if (.not. plane%cut(b)) cycle
         if (plane%below(b) .neqv. pass == 1_I4P) cycle
         call expression%on_block(mesh, b, plane%window(mesh%blocks(b)), v, layers, iostat, iomsg, host)
         if (iostat /= 0_I4P) return
         call plane%paint(mesh%blocks(b), v, layers)
      enddo
   enddo
   endsubroutine paint_plane

   pure subroutine last_operator(text, op, first, open, close)
   !< The last operator of `text` outside strings, `name(`: its first character and its parentheses, `close` 0 if
   !< unbalanced; `op` 0 if there is none.
   character(len=*), intent(in)  :: text  !< Text.
   integer(I4P),     intent(out) :: op    !< Operator.
   integer(I4P),     intent(out) :: first !< First character.
   integer(I4P),     intent(out) :: open  !< Opening parenthesis.
   integer(I4P),     intent(out) :: close !< Closing one.
   character(len=1)              :: quote !< Quote of the string being read, blank if none.
   integer(I4P)                  :: i, k, q !< Counters.
   integer(I4P)                  :: level !< Parentheses open.

   op = 0_I4P
   first = 0_I4P
   open = 0_I4P
   close = 0_I4P
   quote = ' '
   i = 1_I4P
   do while (i <= len(text))
      if (quote /= ' ') then
         if (text(i:i) == quote) quote = ' '
         i = i + 1_I4P
         cycle
      endif
      if (text(i:i) == '"' .or. text(i:i) == "'") quote = text(i:i)
      if (index(NAME_CHARS, text(i:i)) == 0) then
         i = i + 1_I4P
         cycle
      endif
      q = i
      do while (q < len(text))
         if (index(NAME_CHARS, text(q + 1:q + 1)) == 0) exit
         q = q + 1_I4P
      enddo
      do k = 1_I4P, size(OPERATORS, kind=I4P)
         if (text(i:q) /= trim(OPERATORS(k))) cycle
         level = q + verify(text(q + 1:)//'|', ' ')
         if (level > len(text)) cycle
         if (text(level:level) /= '(') cycle
         op = k
         first = i
         open = level
      enddo
      i = q + 1_I4P
   enddo
   if (op == 0_I4P) return
   level = 0_I4P
   do i = open, len(text, kind=I4P)
      if (quote /= ' ') then
         if (text(i:i) == quote) quote = ' '
         cycle
      endif
      select case (text(i:i))
      case ('"', "'")
         quote = text(i:i)
      case ('(')
         level = level + 1_I4P
      case (')')
         level = level - 1_I4P
         if (level == 0_I4P) then
            close = i
            return
         endif
      endselect
   enddo
   endsubroutine last_operator

   pure function is_name(text) result(yes)
   !< Whether `text` is a name in an expression.
   character(len=*), intent(in) :: text !< Text.
   logical                      :: yes  !< It is.

   yes = .false.
   if (len(text) == 0) return
   yes = index(LETTERS, text(1:1)) > 0 .and. verify(text, NAME_CHARS) == 0
   endfunction is_name

   pure subroutine fail(message, iostat, iomsg)
   !< Set an error.
   character(len=*),              intent(in)  :: message !< Message.
   integer(I4P),                  intent(out) :: iostat  !< 1.
   character(len=:), allocatable, intent(out) :: iomsg   !< Message.

   iostat = 1_I4P
   iomsg = message
   endsubroutine fail
endmodule foresight_mesh_fields
