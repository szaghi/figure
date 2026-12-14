!< figure_test_ui_ids, the Fortran core's ID hash and ID stack (figure_ui_hash, figure_ui_idstack), recorded.
program figure_test_ui_ids
!< figure_test_ui_ids, the Fortran core's ID hash and ID stack (figure_ui_hash, figure_ui_idstack), recorded.
!<
!< szaghi/figure#15 P17, P27 (K12): implementation B's IDs checked against the values recorded from B where they equalled
!< Dear ImGui's bit for bit (`ImHashStr`, `ImHashData`, `GetID` in real windows; figure_test_expect,
!< src/tests/data/sbs). The values are checked by blocks of NBLOCK, each block by its 64-bit digest (FNV-1a over the
!< 32-bit IDs, `<part>: block <n>`), the fixed labels' hashes one by one (`labels: fixed`):
!<
!< 1. `ui_hash_str` and `ui_hash_str_len` (`ImHashStr(s, 0, seed)`, `ImHashStr(s, len, seed)`) for NL labels, each with
!<    two seeds: fixed labels (empty, `##`, `###`, runs of `#`, `label###id`, `###` at the start and at the end, a NUL
!<    inside) and pseudo-random ones (letters, digits, spaces, `#` often, two-, three- and four-byte UTF-8 characters,
!<    NULs, lengths up to 1500), seeds 0, -1 and pseudo-random;
!< 2. `ui_hash_int`, `ui_hash_ptr` and `ui_hash_bytes` (`ImHashData` of an `int`, of an 8-byte pointer value and of
!<    bytes), NH values each;
!< 3. the ID stack of two windows' scopes (one named with `###`): NOPS pseudo-random pushes (a label, a label by its
!<    length, an int, a pointer; nesting up to 200 deep, past the stack's first allocation) and pops, after each the
!<    IDs of a label, a label by its length, an int and a pointer in the scope (`GetID`'s four forms).
use, intrinsic :: iso_c_binding, only : c_int, c_int64_t
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, output_unit
use figure_ui_hash, only : ui_hash_bytes, ui_hash_int, ui_hash_ptr, ui_hash_str, ui_hash_str_len
use figure_ui_idstack, only : id_stack, ids_depth, ids_get_int, ids_get_ptr, ids_get_str, ids_get_str_len, ids_pop, &
                              ids_push_int, ids_push_ptr, ids_push_str, ids_push_str_len, ids_reset
use figure_test_expect, only : expect, expect_done

implicit none

integer(int32), parameter :: LMAX = 1600_int32 !< Longest label [bytes].
integer(int32), parameter :: NL = 4000_int32   !< Labels hashed (each with two seeds, both forms).
integer(int32), parameter :: NH = 3000_int32   !< Integers, pointers and byte strings hashed.
integer(int32), parameter :: NOPS = 3000_int32 !< ID stack operations per window.
integer(int32), parameter :: NFIX = 16_int32   !< Fixed labels.
integer(c_int), parameter :: IFIX(4) = [0_c_int, -1_c_int, 1_c_int, -huge(1_c_int) - 1_c_int] !< Fixed ints.
integer(c_int64_t), parameter :: PFIX(3) = [0_c_int64_t, -1_c_int64_t, huge(1_c_int64_t)] !< Fixed pointers.
type(id_stack)                      :: st             !< B's ID stack.
character(len=LMAX)                 :: lab            !< A label.
integer(int8)                       :: bytes(64)      !< Bytes hashed.
integer(c_int)                      :: ival           !< An int hashed.
integer(c_int64_t)                  :: pval           !< A pointer's value hashed.
integer(int64)                      :: rng            !< Pseudo-random state.
integer(int64)                      :: hbits          !< The high half of a pointer value drawn.
integer(int32)                      :: n              !< Label's length.
integer(int32)                      :: k, j, w, seed  !< Counters, window, seed.
integer(int64)                      :: ncmp(3)        !< Values checked: labels, data, stack.
logical                             :: ok             !< The recorded checks passed.
integer(int32), parameter           :: NBLOCK = 500_int32 !< Values per digest checked.
character(len=*), parameter         :: PART_NAME(3) = [character(len=8) :: 'labels', 'data', 'stack'] !< Parts' labels.
integer(int64)                      :: dig(2, 3) = reshape([3421674724_int64, 2216829733_int64, 3421674724_int64, &
                                       2216829733_int64, 3421674724_int64, 2216829733_int64], [2, 3]) !< Parts'
                                                                                 !< digests (FNV-1a, 32-bit halves).
integer(int32)                      :: inblock(3) = 0_int32 !< Values in each part's current block.
integer(int32)                      :: nblocks(3) = 0_int32 !< Blocks checked per part.
integer(int32)                      :: fixedv(4 * NFIX)     !< The fixed labels' hashes (B's), checked as they are.
character(len=*), parameter         :: WNAME(2) = [character(len=16) :: 'ids window', 'Title###ids two'] !< Windows.

rng = 20261128_int64
ncmp = 0_int64

! 1. labels
do k = 1_int32, NFIX + NL
   if (k <= NFIX) then
      call fixed_label(k)
   else
      call random_label()
   endif
   do j = 1_int32, 2_int32
      seed = seed_of(k, j)
      call check_label(seed)
   enddo
enddo
call flush_block(1_int32)
call expect('labels: fixed', fixedv)

! 2. data
do k = 1_int32, NH
   seed = seed_of(k, 1_int32)
   ival = int(next_bits(32_int32) - 2147483648_int64, c_int)
   if (k <= 4_int32) ival = IFIX(k)
   call check_data(ui_hash_int(ival, seed))
   hbits = next_bits(32_int32) ! (the high half drawn first: in one expression the order is the compiler's)
   pval = ior(ishft(hbits, 32), next_bits(32_int32))
   if (k <= 3_int32) pval = PFIX(k)
   call check_data(ui_hash_ptr(pval, seed))
   n = int(next_bits(6_int32), int32) + 1_int32
   do j = 1_int32, n
      bytes(j) = int(next_bits(8_int32) - 128_int64, int8)
   enddo
   call check_data(ui_hash_bytes(bytes(1:n), seed))
enddo
call flush_block(2_int32)

! 3. the ID stack in the windows' scopes
do w = 1_int32, 2_int32
   call ids_reset(st, ui_hash_str(trim(WNAME(w)), 0_int32))
   call check_scope()
   do k = 1_int32, NOPS
      call stack_op()
      call check_scope()
   enddo
   do while (ids_depth(st) > 1_int32)
      call ids_pop(st)
   enddo
   call check_scope()
enddo
call flush_block(3_int32)

write(output_unit, '(A,3(1X,I0),A,3(1X,I0))') 'figure_test_ui_ids: values checked (labels, data, stack):', ncmp, &
                                              '; blocks:', nblocks
call expect_done(ok)
write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
if (.not. ok) error stop 1

contains
   function next_bits(nbits) result(r)
   !< The next `nbits` (at most 32) pseudo-random bits, from a 31-bit LCG drawn twice.
   integer(int32), intent(in) :: nbits !< Bits.
   integer(int64)             :: r     !< Value, 0 to 2**nbits - 1.

   rng = modulo(1103515245_int64 * rng + 12345_int64, 2147483648_int64)
   r = ishft(rng, -15)
   rng = modulo(1103515245_int64 * rng + 12345_int64, 2147483648_int64)
   r = ior(ishft(r, 16), ishft(rng, -15))
   r = iand(r, ishft(1_int64, nbits) - 1_int64)
   endfunction next_bits

   function seed_of(k, j) result(s)
   !< A seed for case `k`, variant `j`: 0, -1, 1, then pseudo-random.
   integer(int32), intent(in) :: k, j !< Case, variant.
   integer(int32)             :: s    !< Seed.

   if (k <= NFIX .and. j == 1_int32) then
      s = 0_int32
   elseif (k <= NFIX) then
      s = -1_int32
   elseif (mod(k, 97_int32) == 0_int32) then
      s = 1_int32
   else
      s = int(next_bits(32_int32) - 2147483648_int64, int32)
   endif
   endfunction seed_of

   subroutine set_label(text)
   !< The label `text` in both forms.
   character(len=*), intent(in) :: text !< Label.

   n = len(text, kind=int32)
   lab(1:n) = text
   endsubroutine set_label

   subroutine fixed_label(k)
   !< The fixed labels: the edge cases of `##` and `###`.
   integer(int32), intent(in) :: k !< Which.

   select case (k)
   case (1)
      call set_label('')
   case (2)
      call set_label('##')
   case (3)
      call set_label('###')
   case (4)
      call set_label('####')
   case (5)
      call set_label('#####')
   case (6)
      call set_label('label###id')
   case (7)
      call set_label('id')
   case (8)
      call set_label('###id')
   case (9)
      call set_label('label###')
   case (10)
      call set_label('##hidden')
   case (11)
      call set_label('a##b###c###d')
   case (12)
      call set_label('Button')
   case (13)
      call set_label('ab' // achar(0) // 'cd')
   case (14)
      call set_label('#')
   case (15)
      call set_label('x#')
   case default
      call set_label('caf' // achar(195) // achar(169) // ' ' // achar(226) // achar(130) // achar(172) // '##' // &
                     achar(240) // achar(159) // achar(152) // achar(128))
   endselect
   endsubroutine fixed_label

   subroutine random_label()
   !< A pseudo-random label: ASCII, `#` often, UTF-8 characters of 2 to 4 bytes, NULs rarely; up to LMAX bytes.
   integer(int32) :: target_len !< Length aimed at.
   integer(int32) :: r          !< Draw.

   select case (next_bits(4_int32))
   case (0)
      target_len = int(next_bits(10_int32), int32) + 500_int32
   case (1:3)
      target_len = int(next_bits(3_int32), int32)
   case default
      target_len = int(next_bits(5_int32), int32)
   endselect
   n = 0_int32
   do while (n < target_len)
      r = int(next_bits(5_int32), int32)
      select case (r)
      case (0:9)
         call put(achar(97 + int(next_bits(4_int32))))
      case (10:11)
         call put(achar(48 + mod(int(next_bits(4_int32)), 10)))
      case (12)
         call put(' ')
      case (13:20)
         call put('#')
      case (21)
         call put(achar(195))
         call put(achar(128 + int(next_bits(5_int32))))
      case (22)
         call put(achar(226))
         call put(achar(130))
         call put(achar(172))
      case (23)
         call put(achar(240))
         call put(achar(159))
         call put(achar(152))
         call put(achar(128 + int(next_bits(4_int32))))
      case (24)
         if (next_bits(3_int32) == 0_int64) then
            call put(achar(0))
         else
            call put('_')
         endif
      case (25)
         call put(achar(128 + int(next_bits(7_int32))))
      case default
         call put(achar(65 + int(next_bits(4_int32))))
      endselect
   enddo
   endsubroutine random_label

   subroutine put(c)
   !< A byte appended to the label (dropped past LMAX).
   character(len=1), intent(in) :: c !< Byte.

   if (n >= LMAX) return
   n = n + 1_int32
   lab(n:n) = c
   endsubroutine put

   subroutine check_label(seed)
   !< The label's two hashes checked.
   integer(int32), intent(in) :: seed !< Seed.
   integer(int32)             :: a    !< Hash.

   a = ui_hash_str(lab(1:n), seed)
   ncmp(1) = ncmp(1) + 1_int64
   call take(1_int32, a)
   if (ncmp(1) <= 4_int64 * NFIX) fixedv(ncmp(1)) = a
   a = ui_hash_str_len(lab(1:n), seed)
   ncmp(1) = ncmp(1) + 1_int64
   call take(1_int32, a)
   if (ncmp(1) <= 4_int64 * NFIX) fixedv(ncmp(1)) = a
   endsubroutine check_label

   subroutine check_data(a)
   !< One `ImHashData` value checked.
   integer(int32), intent(in) :: a !< Hash.

   ncmp(2) = ncmp(2) + 1_int64
   call take(2_int32, a)
   endsubroutine check_data

   subroutine stack_op()
   !< A pseudo-random push or pop (pops more often when deep, never past the base).
   integer(int64) :: r !< Draw.

   r = next_bits(4_int32)
   if (ids_depth(st) > 200_int32) r = 15_int64
   if (r >= 11_int64 .and. ids_depth(st) > 1_int32) then
      call ids_pop(st)
      return
   endif
   call random_label()
   select case (r)
   case (0:3)
      call ids_push_str(st, lab(1:n))
   case (4:5)
      call ids_push_str_len(st, lab(1:n))
   case (6:8)
      ival = int(next_bits(32_int32) - 2147483648_int64, c_int)
      call ids_push_int(st, ival)
   case default
      hbits = next_bits(32_int32) ! (the high half drawn first: in one expression the order is the compiler's)
      pval = ior(ishft(hbits, 32), next_bits(32_int32))
      call ids_push_ptr(st, pval)
   endselect
   endsubroutine stack_op

   subroutine check_scope()
   !< The IDs of a label (both forms), an int and a pointer in the current scope checked.

   call random_label()
   call check_id(ids_get_str(st, lab(1:n)))
   call check_id(ids_get_str_len(st, lab(1:n)))
   ival = int(next_bits(32_int32) - 2147483648_int64, c_int)
   call check_id(ids_get_int(st, ival))
   hbits = next_bits(32_int32) ! (the high half drawn first: in one expression the order is the compiler's)
   pval = ior(ishft(hbits, 32), next_bits(32_int32))
   call check_id(ids_get_ptr(st, pval))
   endsubroutine check_scope

   subroutine check_id(a)
   !< One ID in the scope checked.
   integer(int32), intent(in) :: a !< ID.

   ncmp(3) = ncmp(3) + 1_int64
   call take(3_int32, a)
   endsubroutine check_id

   subroutine take(part, v)
   !< A value of a part folded into its block's digest (FNV-1a over 32-bit words); each NBLOCK values a check.
   integer(int32), intent(in) :: part !< Part.
   integer(int32), intent(in) :: v    !< Value.
   integer(int64), parameter  :: M32 = 4294967295_int64 !< 2**32 - 1.
   integer(int64), parameter  :: P = 435_int64          !< The FNV prime's low part (its high part: 2**40).
   integer(int64)             :: lo, hi, plo            !< Halves, a product.

   lo = ieor(dig(2, part), iand(int(v, int64), M32))
   hi = dig(1, part)
   plo = lo * P
   hi = iand(hi * P + ishft(plo, -32) + ishft(iand(lo, 16777215_int64), 8), M32)
   dig(:, part) = [hi, iand(plo, M32)]
   inblock(part) = inblock(part) + 1_int32
   if (inblock(part) == NBLOCK) call flush_block(part)
   endsubroutine take

   subroutine flush_block(part)
   !< A part's block of values checked by its digest (`<part>: block <n>`), the digest restarted.
   integer(int32), intent(in) :: part !< Part.
   character(len=16)          :: s    !< Digest.
   character(len=16)          :: t    !< Block number.

   if (inblock(part) == 0_int32) return
   nblocks(part) = nblocks(part) + 1_int32
   write(s, '(Z8.8,Z8.8)') dig(1, part), dig(2, part)
   write(t, '(I0)') nblocks(part)
   call expect(trim(PART_NAME(part)) // ': block ' // trim(t), s)
   dig(:, part) = [3421674724_int64, 2216829733_int64]
   inblock(part) = 0_int32
   endsubroutine flush_block
endprogram figure_test_ui_ids
