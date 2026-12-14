!< figure_ui_hash, Dear ImGui's ID hash bit for bit: `ImHashStr` (labels, with `###`) and `ImHashData` (ints, pointers).
module figure_ui_hash
!< figure_ui_hash, Dear ImGui's ID hash bit for bit: `ImHashStr` (labels, with `###`) and `ImHashData` (ints, pointers).
!<
!< szaghi/figure#15 P17, Implementation B of the core. Dear ImGui 1.93 (imgui.cpp, built with `IMGUI_DISABLE_SSE`)
!< hashes an ID with CRC32C (Castagnoli, reflected polynomial 0x82F63B78) through its 256-entry table
!< `GCrc32LookupTable`, the one SSE 4.2's `crc32` instruction computes: the register starts at the complement of the
!< seed, takes each byte as `crc = (crc >> 8) ^ table[(crc & 0xFF) ^ byte]` and is complemented at the end. An ID
!< (`ImGuiID`) is an unsigned 32-bit integer; here it is its bit pattern in an `int32` (negative above 2**31 - 1), and
!< the arithmetic is unsigned on `int64` (`ieor`, `ishft`, `iand`) as #15 §5 asks.
!<
!< - `ui_hash_str`: `ImHashStr(s, 0, seed)`, a zero-terminated label (what `GetID(label)` and `PushID(label)` hash):
!<   the hash stops at the first NUL of `s` or at its end; `###` resets the register to the seed's complement at that
!<   point, so `"label###id"` hashes as `"id"`; `##` is hashed as any other two characters.
!< - `ui_hash_str_len`: `ImHashStr(s, len(s), seed)`, a label given by its length (`GetID(begin, end)`): NULs are
!<   hashed, `###` resets as above. An empty slice gives the seed (Dear ImGui reads a length 0 as zero-terminated, and
!<   an empty zero-terminated label hashes to the seed).
!< - `ui_hash_int`, `ui_hash_ptr`, `ui_hash_bytes`: `ImHashData` of an `int` (4 bytes), of a pointer's value (8 bytes)
!<   and of bytes, no `###` handling. The integers are hashed as their little-endian bytes, the memory order of the
!<   platforms FIGURE runs on (x86-64, aarch64).
!<
!< The label is hashed in place as a character slice (`label(1:n)`): no copy, no allocation.
use, intrinsic :: iso_fortran_env, only : int8, int32, int64

implicit none
private
public :: ui_hash_str, ui_hash_str_len, ui_hash_int, ui_hash_ptr, ui_hash_bytes, ui_id_from_u32, ui_u32_from_id, ui_id_hex8

integer(int64), parameter :: M32 = 4294967295_int64 !< 0xFFFFFFFF: the low 32 bits.
integer(int64), parameter :: U32 = 4294967296_int64 !< 2**32.
integer(int64), parameter :: I32 = 2147483648_int64 !< 2**31.
integer(int64), parameter :: M8 = 255_int64         !< 0xFF: a byte.
integer,        parameter :: HASH = 35              !< `'#'`.
integer(int64), parameter :: LUT(0:255) = [ & !< `GCrc32LookupTable` (imgui.cpp, the CRC32C one).
   int(z'00000000', int64), int(z'F26B8303', int64), int(z'E13B70F7', int64), int(z'1350F3F4', int64), &
   int(z'C79A971F', int64), int(z'35F1141C', int64), int(z'26A1E7E8', int64), int(z'D4CA64EB', int64), &
   int(z'8AD958CF', int64), int(z'78B2DBCC', int64), int(z'6BE22838', int64), int(z'9989AB3B', int64), &
   int(z'4D43CFD0', int64), int(z'BF284CD3', int64), int(z'AC78BF27', int64), int(z'5E133C24', int64), &
   int(z'105EC76F', int64), int(z'E235446C', int64), int(z'F165B798', int64), int(z'030E349B', int64), &
   int(z'D7C45070', int64), int(z'25AFD373', int64), int(z'36FF2087', int64), int(z'C494A384', int64), &
   int(z'9A879FA0', int64), int(z'68EC1CA3', int64), int(z'7BBCEF57', int64), int(z'89D76C54', int64), &
   int(z'5D1D08BF', int64), int(z'AF768BBC', int64), int(z'BC267848', int64), int(z'4E4DFB4B', int64), &
   int(z'20BD8EDE', int64), int(z'D2D60DDD', int64), int(z'C186FE29', int64), int(z'33ED7D2A', int64), &
   int(z'E72719C1', int64), int(z'154C9AC2', int64), int(z'061C6936', int64), int(z'F477EA35', int64), &
   int(z'AA64D611', int64), int(z'580F5512', int64), int(z'4B5FA6E6', int64), int(z'B93425E5', int64), &
   int(z'6DFE410E', int64), int(z'9F95C20D', int64), int(z'8CC531F9', int64), int(z'7EAEB2FA', int64), &
   int(z'30E349B1', int64), int(z'C288CAB2', int64), int(z'D1D83946', int64), int(z'23B3BA45', int64), &
   int(z'F779DEAE', int64), int(z'05125DAD', int64), int(z'1642AE59', int64), int(z'E4292D5A', int64), &
   int(z'BA3A117E', int64), int(z'4851927D', int64), int(z'5B016189', int64), int(z'A96AE28A', int64), &
   int(z'7DA08661', int64), int(z'8FCB0562', int64), int(z'9C9BF696', int64), int(z'6EF07595', int64), &
   int(z'417B1DBC', int64), int(z'B3109EBF', int64), int(z'A0406D4B', int64), int(z'522BEE48', int64), &
   int(z'86E18AA3', int64), int(z'748A09A0', int64), int(z'67DAFA54', int64), int(z'95B17957', int64), &
   int(z'CBA24573', int64), int(z'39C9C670', int64), int(z'2A993584', int64), int(z'D8F2B687', int64), &
   int(z'0C38D26C', int64), int(z'FE53516F', int64), int(z'ED03A29B', int64), int(z'1F682198', int64), &
   int(z'5125DAD3', int64), int(z'A34E59D0', int64), int(z'B01EAA24', int64), int(z'42752927', int64), &
   int(z'96BF4DCC', int64), int(z'64D4CECF', int64), int(z'77843D3B', int64), int(z'85EFBE38', int64), &
   int(z'DBFC821C', int64), int(z'2997011F', int64), int(z'3AC7F2EB', int64), int(z'C8AC71E8', int64), &
   int(z'1C661503', int64), int(z'EE0D9600', int64), int(z'FD5D65F4', int64), int(z'0F36E6F7', int64), &
   int(z'61C69362', int64), int(z'93AD1061', int64), int(z'80FDE395', int64), int(z'72966096', int64), &
   int(z'A65C047D', int64), int(z'5437877E', int64), int(z'4767748A', int64), int(z'B50CF789', int64), &
   int(z'EB1FCBAD', int64), int(z'197448AE', int64), int(z'0A24BB5A', int64), int(z'F84F3859', int64), &
   int(z'2C855CB2', int64), int(z'DEEEDFB1', int64), int(z'CDBE2C45', int64), int(z'3FD5AF46', int64), &
   int(z'7198540D', int64), int(z'83F3D70E', int64), int(z'90A324FA', int64), int(z'62C8A7F9', int64), &
   int(z'B602C312', int64), int(z'44694011', int64), int(z'5739B3E5', int64), int(z'A55230E6', int64), &
   int(z'FB410CC2', int64), int(z'092A8FC1', int64), int(z'1A7A7C35', int64), int(z'E811FF36', int64), &
   int(z'3CDB9BDD', int64), int(z'CEB018DE', int64), int(z'DDE0EB2A', int64), int(z'2F8B6829', int64), &
   int(z'82F63B78', int64), int(z'709DB87B', int64), int(z'63CD4B8F', int64), int(z'91A6C88C', int64), &
   int(z'456CAC67', int64), int(z'B7072F64', int64), int(z'A457DC90', int64), int(z'563C5F93', int64), &
   int(z'082F63B7', int64), int(z'FA44E0B4', int64), int(z'E9141340', int64), int(z'1B7F9043', int64), &
   int(z'CFB5F4A8', int64), int(z'3DDE77AB', int64), int(z'2E8E845F', int64), int(z'DCE5075C', int64), &
   int(z'92A8FC17', int64), int(z'60C37F14', int64), int(z'73938CE0', int64), int(z'81F80FE3', int64), &
   int(z'55326B08', int64), int(z'A759E80B', int64), int(z'B4091BFF', int64), int(z'466298FC', int64), &
   int(z'1871A4D8', int64), int(z'EA1A27DB', int64), int(z'F94AD42F', int64), int(z'0B21572C', int64), &
   int(z'DFEB33C7', int64), int(z'2D80B0C4', int64), int(z'3ED04330', int64), int(z'CCBBC033', int64), &
   int(z'A24BB5A6', int64), int(z'502036A5', int64), int(z'4370C551', int64), int(z'B11B4652', int64), &
   int(z'65D122B9', int64), int(z'97BAA1BA', int64), int(z'84EA524E', int64), int(z'7681D14D', int64), &
   int(z'2892ED69', int64), int(z'DAF96E6A', int64), int(z'C9A99D9E', int64), int(z'3BC21E9D', int64), &
   int(z'EF087A76', int64), int(z'1D63F975', int64), int(z'0E330A81', int64), int(z'FC588982', int64), &
   int(z'B21572C9', int64), int(z'407EF1CA', int64), int(z'532E023E', int64), int(z'A145813D', int64), &
   int(z'758FE5D6', int64), int(z'87E466D5', int64), int(z'94B49521', int64), int(z'66DF1622', int64), &
   int(z'38CC2A06', int64), int(z'CAA7A905', int64), int(z'D9F75AF1', int64), int(z'2B9CD9F2', int64), &
   int(z'FF56BD19', int64), int(z'0D3D3E1A', int64), int(z'1E6DCDEE', int64), int(z'EC064EED', int64), &
   int(z'C38D26C4', int64), int(z'31E6A5C7', int64), int(z'22B65633', int64), int(z'D0DDD530', int64), &
   int(z'0417B1DB', int64), int(z'F67C32D8', int64), int(z'E52CC12C', int64), int(z'1747422F', int64), &
   int(z'49547E0B', int64), int(z'BB3FFD08', int64), int(z'A86F0EFC', int64), int(z'5A048DFF', int64), &
   int(z'8ECEE914', int64), int(z'7CA56A17', int64), int(z'6FF599E3', int64), int(z'9D9E1AE0', int64), &
   int(z'D3D3E1AB', int64), int(z'21B862A8', int64), int(z'32E8915C', int64), int(z'C083125F', int64), &
   int(z'144976B4', int64), int(z'E622F5B7', int64), int(z'F5720643', int64), int(z'07198540', int64), &
   int(z'590AB964', int64), int(z'AB613A67', int64), int(z'B831C993', int64), int(z'4A5A4A90', int64), &
   int(z'9E902E7B', int64), int(z'6CFBAD78', int64), int(z'7FAB5E8C', int64), int(z'8DC0DD8F', int64), &
   int(z'E330A81A', int64), int(z'115B2B19', int64), int(z'020BD8ED', int64), int(z'F0605BEE', int64), &
   int(z'24AA3F05', int64), int(z'D6C1BC06', int64), int(z'C5914FF2', int64), int(z'37FACCF1', int64), &
   int(z'69E9F0D5', int64), int(z'9B8273D6', int64), int(z'88D28022', int64), int(z'7AB90321', int64), &
   int(z'AE7367CA', int64), int(z'5C18E4C9', int64), int(z'4F48173D', int64), int(z'BD23943E', int64), &
   int(z'F36E6F75', int64), int(z'0105EC76', int64), int(z'12551F82', int64), int(z'E03E9C81', int64), &
   int(z'34F4F86A', int64), int(z'C69F7B69', int64), int(z'D5CF889D', int64), int(z'27A40B9E', int64), &
   int(z'79B737BA', int64), int(z'8BDCB4B9', int64), int(z'988C474D', int64), int(z'6AE7C44E', int64), &
   int(z'BE2DA0A5', int64), int(z'4C4623A6', int64), int(z'5F16D052', int64), int(z'AD7D5351', int64) ]

contains
   pure function ui_hash_str(s, seed) result(id)
   !< `ImHashStr(s, 0, seed)`: the zero-terminated label `s` (up to its first NUL or its end), `###` resetting.
   character(len=*), intent(in) :: s    !< Label.
   integer(int32),   intent(in) :: seed !< Seed (an ID's bit pattern; 0 at the root).
   integer(int32)               :: id   !< ID (`ImGuiID`'s bit pattern).

   id = hash_label(s, seed, .true.)
   endfunction ui_hash_str

   pure function ui_hash_str_len(s, seed) result(id)
   !< `ImHashStr(s, len(s), seed)`: the label `s` given by its length (NULs hashed), `###` resetting; empty: the seed.
   character(len=*), intent(in) :: s    !< Label.
   integer(int32),   intent(in) :: seed !< Seed.
   integer(int32)               :: id   !< ID.

   id = hash_label(s, seed, .false.)
   endfunction ui_hash_str_len

   pure function ui_hash_int(n, seed) result(id)
   !< `ImHashData(&n, sizeof(int), seed)`: an `int`'s 4 bytes, little-endian (`GetID(int)`, `PushID(int)`).
   integer(int32), intent(in) :: n    !< Integer.
   integer(int32), intent(in) :: seed !< Seed.
   integer(int32)             :: id   !< ID.
   integer(int64)             :: v    !< `n`'s bits, unsigned.
   integer(int64)             :: crc  !< CRC register.

   v = iand(int(n, int64), M32)
   crc = ieor(iand(int(seed, int64), M32), M32)
   ! the 4 bytes written out (constant shifts: nvfortran calls its runtime for an `int64` shift by a variable)
   crc = ieor(ishft(crc, -8), LUT(iand(ieor(crc, v), M8)))
   crc = ieor(ishft(crc, -8), LUT(iand(ieor(crc, ishft(v, -8)), M8)))
   crc = ieor(ishft(crc, -8), LUT(iand(ieor(crc, ishft(v, -16)), M8)))
   crc = ieor(ishft(crc, -8), LUT(iand(ieor(crc, ishft(v, -24)), M8)))
   id = ui_id_from_u32(ieor(crc, M32))
   endfunction ui_hash_int

   pure function ui_hash_ptr(p, seed) result(id)
   !< `ImHashData(&ptr, sizeof(void*), seed)`: a pointer's value's 8 bytes, little-endian (`GetID(const void*)`).
   integer(int64), intent(in) :: p    !< Pointer's value (an address, or any 64-bit key).
   integer(int32), intent(in) :: seed !< Seed.
   integer(int32)             :: id   !< ID.
   integer(int64)             :: crc  !< CRC register.
   integer(int32)             :: k    !< Byte.

   crc = ieor(iand(int(seed, int64), M32), M32)
   do k = 0_int32, 7_int32
      crc = ieor(ishft(crc, -8), LUT(iand(ieor(crc, ishft(p, -8 * k)), M8)))
   enddo
   id = ui_id_from_u32(ieor(crc, M32))
   endfunction ui_hash_ptr

   pure function ui_hash_bytes(b, seed) result(id)
   !< `ImHashData(b, size(b), seed)`: bytes (no `###` handling).
   integer(int8),  intent(in) :: b(:) !< Bytes.
   integer(int32), intent(in) :: seed !< Seed.
   integer(int32)             :: id   !< ID.
   integer(int64)             :: crc  !< CRC register.
   integer(int32)             :: k    !< Byte.

   crc = ieor(iand(int(seed, int64), M32), M32)
   do k = 1_int32, size(b, kind=int32)
      crc = ieor(ishft(crc, -8), LUT(iand(ieor(crc, int(b(k), int64)), M8)))
   enddo
   id = ui_id_from_u32(ieor(crc, M32))
   endfunction ui_hash_bytes

   elemental function ui_id_from_u32(u) result(id)
   !< An unsigned 32-bit value (0 to 2**32 - 1, in an `int64`) as an ID's bit pattern in an `int32`.
   integer(int64), intent(in) :: u  !< Unsigned value.
   integer(int32)             :: id !< Bit pattern.

   if (u >= I32) then
      id = int(u - U32, int32)
   else
      id = int(u, int32)
   endif
   endfunction ui_id_from_u32

   elemental function ui_u32_from_id(id) result(u)
   !< An ID's bit pattern as its unsigned value (0 to 2**32 - 1, in an `int64`): what Dear ImGui prints, `%08X`.
   integer(int32), intent(in) :: id !< Bit pattern.
   integer(int64)             :: u  !< Unsigned value.

   u = iand(int(id, int64), M32)
   endfunction ui_u32_from_id

   pure function ui_id_hex8(id) result(hex)
   !< An ID's 32 bits as `%08X` (the windows' names of children and dock spaces, each frame: no formatted write).
   integer(int32), intent(in)   :: id  !< ID.
   character(len=8)             :: hex !< Eight upper-case hexadecimal digits.
   character(len=16), parameter :: DIGITS = '0123456789ABCDEF' !< The digits.
   integer(int64)               :: v   !< Bits left.
   integer(int32)               :: k, d !< Place, digit.

   v = iand(int(id, int64), M32)
   do k = 8_int32, 1_int32, -1_int32
      d = int(iand(v, 15_int64), int32)
      hex(k:k) = DIGITS(d + 1_int32:d + 1_int32)
      v = ishft(v, -4)
   enddo
   endfunction ui_id_hex8

   pure function hash_label(s, seed, zero_terminated) result(id)
   !< `ImHashStr`'s two loops: zero-terminated (stops at a NUL) or by length; `###` resets the register to `~seed`.
   character(len=*), intent(in) :: s               !< Label.
   integer(int32),   intent(in) :: seed            !< Seed.
   logical,          intent(in) :: zero_terminated !< Stop at the first NUL.
   integer(int32)               :: id              !< ID.
   integer(int64)               :: crc0            !< `~seed`.
   integer(int64)               :: crc             !< CRC register.
   integer                      :: c               !< Byte.
   integer                      :: i, n            !< Position, length.

   crc0 = ieor(iand(int(seed, int64), M32), M32)
   crc = crc0
   n = len(s)
   i = 1
   do while (i <= n)
      c = iand(ichar(s(i:i)), 255)
      if (c <= HASH) then ! a NUL or a `#` (one test a byte for the usual ones)
         if (c == 0 .and. zero_terminated) exit
         if (c == HASH .and. i + 2 <= n) then
            if (s(i + 1:i + 1) == '#' .and. s(i + 2:i + 2) == '#') then ! (no string comparison's call)
               crc = crc0
               i = i + 3
               cycle
            endif
         endif
      endif
      crc = ieor(ishft(crc, -8), LUT(iand(ieor(crc, int(c, int64)), M8)))
      i = i + 1
   enddo
   id = ui_id_from_u32(ieor(crc, M32))
   endfunction hash_label
endmodule figure_ui_hash
