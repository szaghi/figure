!< figure_test_ui_ids, the Fortran core's ID hash and ID stack (figure_ui_hash, figure_ui_idstack) against Dear ImGui's.
program figure_test_ui_ids
!< figure_test_ui_ids, the Fortran core's ID hash and ID stack (figure_ui_hash, figure_ui_idstack) against Dear ImGui's.
!<
!< szaghi/figure#15 P17, Implementation B. Checked, each value equal bit for bit to Dear ImGui's in the same program:
!<
!< 1. `ui_hash_str` and `ui_hash_str_len` against `ImHashStr(s, 0, seed)` and `ImHashStr(s, len, seed)` (cimgui's
!<    `igImHashStr`) for NL labels, each with two seeds: fixed labels (empty, `##`, `###`, runs of `#`, `label###id`,
!<    `###` at the start and at the end, a NUL inside) and pseudo-random ones (letters, digits, spaces, `#` often,
!<    two-, three- and four-byte UTF-8 characters, NULs, lengths up to 1500), seeds 0, -1 and pseudo-random;
!< 2. `ui_hash_int`, `ui_hash_ptr` and `ui_hash_bytes` against `ImHashData` (`igImHashData`) of an `int`, of an
!<    8-byte pointer value and of bytes, NH values each;
!< 3. the ID stack inside two real Dear ImGui windows (one named with `###`), headless: NOPS pseudo-random pushes
!<    (`PushID` of a label, of a label by its length, of an int, of a pointer; nesting up to 200 deep, past the stack's
!<    first allocation) and pops, after each the IDs of a label, a label by its length, an int and a pointer in the
!<    scope compared with `GetID`'s (`igGetID_Str`, `igGetID_StrStr`, `igGetID_Int`, `igGetID_Ptr`).
use, intrinsic :: iso_c_binding, only : c_char, c_int, c_int64_t, c_loc, c_null_char, c_null_ptr, c_ptr, c_size_t
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, output_unit
use figure, only : app_object
use figure_cimgui, only : igBegin, igEnd, igGetID_Int, igGetID_Ptr, igGetID_Str, igPopID, igPushID_Int, igPushID_Ptr, &
                          igPushID_Str
use figure_ui_hash, only : ui_hash_bytes, ui_hash_int, ui_hash_ptr, ui_hash_str, ui_hash_str_len
use figure_ui_idstack, only : id_stack, ids_depth, ids_get_int, ids_get_ptr, ids_get_str, ids_get_str_len, ids_pop, &
                              ids_push_int, ids_push_ptr, ids_push_str, ids_push_str_len, ids_reset

implicit none

interface
   function igImHashStr(data, data_size, seed) result(res) bind(C, name='igImHashStr')
   !< ImHashStr(const char*, size_t, ImGuiID), imgui_internal.h.
   import :: c_int, c_ptr, c_size_t
   implicit none
   type(c_ptr),       value :: data      !< C `const char*`.
   integer(c_size_t), value :: data_size !< C `size_t`: 0 for a zero-terminated label.
   integer(c_int),    value :: seed      !< C `ImGuiID`.
   integer(c_int)           :: res       !< Result, C `ImGuiID`.
   endfunction igImHashStr

   function igImHashData(data, data_size, seed) result(res) bind(C, name='igImHashData')
   !< ImHashData(const void*, size_t, ImGuiID), imgui_internal.h.
   import :: c_int, c_ptr, c_size_t
   implicit none
   type(c_ptr),       value :: data      !< C `const void*`.
   integer(c_size_t), value :: data_size !< C `size_t`.
   integer(c_int),    value :: seed      !< C `ImGuiID`.
   integer(c_int)           :: res       !< Result, C `ImGuiID`.
   endfunction igImHashData

   function get_id_range(str_begin, str_end) result(res) bind(C, name='igGetID_StrStr')
   !< ImGui::GetID(const char*, const char*), imgui.h: the bounds as pointers.
   import :: c_int, c_ptr
   implicit none
   type(c_ptr), value :: str_begin !< C `const char*`.
   type(c_ptr), value :: str_end   !< C `const char*`.
   integer(c_int)     :: res       !< Result, C `ImGuiID`.
   endfunction get_id_range

   subroutine push_id_range(str_begin, str_end) bind(C, name='igPushID_StrStr')
   !< ImGui::PushID(const char*, const char*), imgui.h: the bounds as pointers.
   import :: c_ptr
   implicit none
   type(c_ptr), value :: str_begin !< C `const char*`.
   type(c_ptr), value :: str_end   !< C `const char*`.
   endsubroutine push_id_range
endinterface

integer(int32), parameter :: LMAX = 1600_int32 !< Longest label [bytes].
integer(int32), parameter :: NL = 4000_int32   !< Labels hashed (each with two seeds, both forms).
integer(int32), parameter :: NH = 3000_int32   !< Integers, pointers and byte strings hashed.
integer(int32), parameter :: NOPS = 3000_int32 !< ID stack operations per window.
integer(int32), parameter :: NFIX = 16_int32   !< Fixed labels.
integer(c_int), parameter :: IFIX(4) = [0_c_int, -1_c_int, 1_c_int, -huge(1_c_int) - 1_c_int] !< Fixed ints.
integer(c_int64_t), parameter :: PFIX(3) = [0_c_int64_t, -1_c_int64_t, huge(1_c_int64_t)] !< Fixed pointers.
type(app_object)                    :: app            !< Application.
type(id_stack)                      :: st             !< B's ID stack.
character(kind=c_char), target      :: buf(0:LMAX)    !< A label for C, NUL-terminated.
character(len=LMAX)                 :: lab            !< The same label for B.
integer(int8),          target      :: bytes(64)      !< Bytes hashed.
integer(c_int),         target      :: ival           !< An int hashed.
integer(c_int64_t),     target      :: pval           !< A pointer's value hashed.
integer(int64)                      :: rng            !< Pseudo-random state.
integer(int32)                      :: n              !< Label's length.
integer(int32)                      :: k, j, w, seed  !< Counters, window, seed.
integer(int32)                      :: nbad(3)        !< Mismatches: labels, data, stack.
integer(int64)                      :: ncmp(3)        !< Comparisons: labels, data, stack.
logical                             :: test_passed(3) !< Per-part outcome.
character(len=*), parameter         :: WNAME(2) = [character(len=16) :: 'ids window', 'Title###ids two'] !< Windows.

rng = 20261128_int64
nbad = 0_int32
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
test_passed(1) = nbad(1) == 0_int32

! 2. data
do k = 1_int32, NH
   seed = seed_of(k, 1_int32)
   ival = int(next_bits(32_int32) - 2147483648_int64, c_int)
   if (k <= 4_int32) ival = IFIX(k)
   call check_data(ui_hash_int(ival, seed), igImHashData(c_loc(ival), 4_c_size_t, seed), 'int')
   pval = ior(ishft(next_bits(32_int32), 32), next_bits(32_int32))
   if (k <= 3_int32) pval = PFIX(k)
   call check_data(ui_hash_ptr(pval, seed), igImHashData(c_loc(pval), 8_c_size_t, seed), 'pointer')
   n = int(next_bits(6_int32), int32) + 1_int32
   do j = 1_int32, n
      bytes(j) = int(next_bits(8_int32) - 128_int64, int8)
   enddo
   call check_data(ui_hash_bytes(bytes(1:n), seed), igImHashData(c_loc(bytes), int(n, c_size_t), seed), 'bytes')
enddo
test_passed(2) = nbad(2) == 0_int32

! 3. the ID stack in real windows
call app%init_headless(640_int32, 480_int32)
if (.not. app%next_frame()) error stop 'figure_test_ui_ids: next_frame returned false headless'
do w = 1_int32, 2_int32
   if (igBegin(trim(WNAME(w)) // c_null_char, c_null_ptr, 0_c_int)) continue
   call ids_reset(st, ui_hash_str(trim(WNAME(w)), 0_int32))
   call check_scope()
   do k = 1_int32, NOPS
      call stack_op()
      call check_scope()
   enddo
   do while (ids_depth(st) > 1_int32)
      call igPopID()
      call ids_pop(st)
   enddo
   call check_scope()
   call igEnd()
enddo
if (.not. app%next_frame()) error stop 'figure_test_ui_ids: next_frame returned false headless'
call app%destroy()
test_passed(3) = nbad(3) == 0_int32

write(output_unit, '(A,3(1X,I0),A,3(1X,I0))') 'figure_test_ui_ids: comparisons (labels, data, stack):', ncmp, &
                                              '; mismatches (labels, data, stack):', nbad
write(output_unit, '(A,*(L2))') 'figure_test_ui_ids checks:', test_passed
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed)
if (.not. all(test_passed)) error stop 1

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
   integer(int32)               :: i    !< Byte.

   n = len(text, kind=int32)
   lab(1:n) = text
   do i = 1_int32, n
      buf(i - 1_int32) = text(i:i)
   enddo
   buf(n) = c_null_char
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
   buf(n) = c_null_char
   endsubroutine random_label

   subroutine put(c)
   !< A byte appended to the label (dropped past LMAX).
   character(len=1), intent(in) :: c !< Byte.

   if (n >= LMAX) return
   n = n + 1_int32
   lab(n:n) = c
   buf(n - 1_int32) = c
   endsubroutine put

   subroutine check_label(seed)
   !< The label's two hashes, B's and Dear ImGui's, compared.
   integer(int32), intent(in) :: seed !< Seed.
   integer(int32)             :: a, b !< B's, Dear ImGui's.

   a = ui_hash_str(lab(1:n), seed)
   b = int(igImHashStr(c_loc(buf), 0_c_size_t, int(seed, c_int)), int32)
   ncmp(1) = ncmp(1) + 1_int64
   if (a /= b) call bad(1_int32, 'ImHashStr zero-terminated', a, b)
   a = ui_hash_str_len(lab(1:n), seed)
   b = int(igImHashStr(c_loc(buf), int(n, c_size_t), int(seed, c_int)), int32)
   ncmp(1) = ncmp(1) + 1_int64
   if (a /= b) call bad(1_int32, 'ImHashStr by length', a, b)
   endsubroutine check_label

   subroutine check_data(a, b, what)
   !< One `ImHashData` value, B's and Dear ImGui's, compared.
   integer(int32),   intent(in) :: a    !< B's.
   integer(c_int),   intent(in) :: b    !< Dear ImGui's.
   character(len=*), intent(in) :: what !< What was hashed.

   ncmp(2) = ncmp(2) + 1_int64
   if (a /= int(b, int32)) call bad(2_int32, 'ImHashData ' // what, a, int(b, int32))
   endsubroutine check_data

   subroutine bad(part, what, a, b)
   !< A mismatch counted, the first few printed.
   integer(int32),   intent(in) :: part !< Part.
   character(len=*), intent(in) :: what !< What.
   integer(int32),   intent(in) :: a, b !< B's, Dear ImGui's.

   nbad(part) = nbad(part) + 1_int32
   if (nbad(part) <= 5_int32) write(output_unit, '(A,A,A,I0,A,Z8.8,A,Z8.8)') 'mismatch: ', what, ', length ', n, &
                                                                             ', B ', a, ', Dear ImGui ', b
   endsubroutine bad

   subroutine stack_op()
   !< A pseudo-random push or pop on both stacks (pops more often when deep, never past the base).
   integer(int64)              :: r !< Draw.
   type(c_ptr)                 :: p !< A pointer value.

   r = next_bits(4_int32)
   if (ids_depth(st) > 200_int32) r = 15_int64
   if (r >= 11_int64 .and. ids_depth(st) > 1_int32) then
      call igPopID()
      call ids_pop(st)
      return
   endif
   call random_label()
   select case (r)
   case (0:3)
      call igPushID_Str(buf)
      call ids_push_str(st, lab(1:n))
   case (4:5)
      call push_id_range(c_loc(buf(0)), c_loc(buf(n)))
      call ids_push_str_len(st, lab(1:n))
   case (6:8)
      ival = int(next_bits(32_int32) - 2147483648_int64, c_int)
      call igPushID_Int(ival)
      call ids_push_int(st, ival)
   case default
      pval = ior(ishft(next_bits(32_int32), 32), next_bits(32_int32))
      p = transfer(pval, p)
      call igPushID_Ptr(p)
      call ids_push_ptr(st, pval)
   endselect
   endsubroutine stack_op

   subroutine check_scope()
   !< The IDs of a label (both forms), an int and a pointer in the current scope, B's and Dear ImGui's.
   type(c_ptr) :: p !< A pointer value.

   call random_label()
   call compare(ids_get_str(st, lab(1:n)), igGetID_Str(buf), 'GetID(label)')
   call compare(ids_get_str_len(st, lab(1:n)), get_id_range(c_loc(buf(0)), c_loc(buf(n))), 'GetID(begin, end)')
   ival = int(next_bits(32_int32) - 2147483648_int64, c_int)
   call compare(ids_get_int(st, ival), igGetID_Int(ival), 'GetID(int)')
   pval = ior(ishft(next_bits(32_int32), 32), next_bits(32_int32))
   p = transfer(pval, p)
   call compare(ids_get_ptr(st, pval), igGetID_Ptr(p), 'GetID(ptr)')
   endsubroutine check_scope

   subroutine compare(a, b, what)
   !< One ID in the scope, B's and Dear ImGui's, compared.
   integer(int32),   intent(in) :: a    !< B's.
   integer(c_int),   intent(in) :: b    !< Dear ImGui's.
   character(len=*), intent(in) :: what !< Which.

   ncmp(3) = ncmp(3) + 1_int64
   if (a /= int(b, int32)) then
      call bad(3_int32, what, a, int(b, int32))
      if (nbad(3) <= 5_int32) write(output_unit, '(A,I0)') '  stack depth ', ids_depth(st)
   endif
   endsubroutine compare
endprogram figure_test_ui_ids
