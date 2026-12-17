!< foresight_deflate, a zlib encoder (RFC 1950 and 1951): the compressed images of the SVG, HTML and PDF devices.
module foresight_deflate
!< foresight_deflate, a zlib encoder (RFC 1950 and 1951): the compressed images of the SVG, HTML and PDF devices.
!<
!< LZ77 over a 32 KiB window, matches found through hash chains of the next four bytes, then each block coded with the
!< dynamic Huffman codes of its own symbols (code lengths run-length coded), or stored when that is smaller. Two
!< efforts: `DEFLATE_FAST` probes one candidate per position and indexes match starts only; `DEFLATE_BEST` probes up to
!< eight and indexes every position. Pure and stateless (no module variable): threads may compress at once, and the
!< same data gives the same bytes on every compiler.
use penf, only : I1P, I4P, I8P

implicit none
private
public :: deflate
public :: DEFLATE_FAST
public :: DEFLATE_BEST

integer(I4P), parameter :: DEFLATE_FAST = 1_I4P  !< One probe of the hash chain a position.
integer(I4P), parameter :: DEFLATE_BEST = 8_I4P  !< Up to eight probes.
integer(I4P), parameter :: HASH_BITS = 15_I4P    !< Hash table size, a power of 2.
integer(I4P), parameter :: HASH_SIZE = 2_I4P**HASH_BITS !< Hash heads.
integer(I4P), parameter :: WINDOW = 32768_I4P    !< LZ77 window.
integer(I4P), parameter :: MAX_MATCH = 258_I4P   !< Longest match.
integer(I4P), parameter :: MIN_MATCH = 4_I4P     !< Shortest match coded (the hash covers four bytes).
integer(I4P), parameter :: BLOCK_TOKENS = 32768_I4P !< Tokens a block.
integer(I4P), parameter :: LENGTH_BASE(0:28) = [3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, &
                                                67, 83, 99, 115, 131, 163, 195, 227, 258] !< Length bases.
integer(I4P), parameter :: LENGTH_EXTRA(0:28) = [0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, &
                                                 5, 5, 5, 5, 0] !< Length extra bits.
integer(I4P), parameter :: DISTANCE_BASE(0:29) = [1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, &
                                                  513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, &
                                                  24577] !< Distance bases.
integer(I4P), parameter :: DISTANCE_EXTRA(0:29) = [0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, &
                                                   10, 11, 11, 12, 12, 13, 13] !< Distance extra bits.
integer(I4P), parameter :: ORDER(0:18) = [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15] !< Order of
                                                                                                        !< the code
                                                                                                        !< length codes.

type :: bit_writer
   !< The output, bits packed from the least significant (RFC 1951).
   integer(I1P), allocatable :: bytes(:)        !< Bytes written.
   integer(I4P)              :: used = 0_I4P    !< Bytes in use.
   integer(I8P)              :: buffer = 0_I8P  !< Bits not yet written.
   integer(I4P)              :: bits = 0_I4P    !< Bits in the buffer.
endtype bit_writer

contains
   pure function deflate(data, effort) result(stream)
   !< The zlib stream of `data`, compressed at `effort` (`DEFLATE_FAST` when absent).
   integer(I1P), intent(in)           :: data(:)   !< Data.
   integer(I4P), intent(in), optional :: effort    !< `DEFLATE_FAST` or `DEFLATE_BEST`.
   integer(I1P), allocatable          :: stream(:) !< zlib stream.
   type(bit_writer)                   :: w         !< Output.
   integer(I4P), allocatable          :: head(:)   !< Last position of each hash, 0 for none.
   integer(I4P), allocatable          :: chain(:)  !< Previous position of the same hash, by position modulo the window.
   integer(I4P), allocatable          :: length(:) !< Token: a literal (0..255, distance 0) or a match length.
   integer(I4P), allocatable          :: distance(:) !< Token: the match distance, 0 for a literal.
   integer(I4P), allocatable          :: u(:)      !< Data, 0..255.
   integer(I4P)                       :: probes    !< Probes a position.
   integer(I4P)                       :: n         !< Data size.
   integer(I4P)                       :: i         !< Position.
   integer(I4P)                       :: tokens    !< Tokens of the block.
   integer(I4P)                       :: start     !< First position of the block.
   integer(I4P)                       :: best      !< Longest match found.
   integer(I4P)                       :: best_distance !< Its distance.
   integer(I4P)                       :: j         !< Position.

   probes = DEFLATE_FAST
   if (present(effort)) probes = max(1_I4P, effort)
   n = size(data, kind=I4P)
   allocate(u(n + 4_I4P))
   u = 0_I4P
   do i = 1_I4P, n
      u(i) = iand(int(data(i), I4P), 255_I4P)
   enddo
   allocate(w%bytes(max(64_I4P, n + n / 8_I4P + 1024_I4P)))
   call put_byte(w, 120_I4P)
   call put_byte(w, 1_I4P)
   allocate(head(0:HASH_SIZE - 1_I4P), chain(0:WINDOW - 1_I4P), length(BLOCK_TOKENS), distance(BLOCK_TOKENS))
   head = 0_I4P
   chain = 0_I4P
   i = 1_I4P
   tokens = 0_I4P
   start = 1_I4P
   do
      if (tokens == BLOCK_TOKENS .or. i > n) then
         call put_block(w, u, start, i - 1_I4P, length, distance, tokens, i > n)
         if (i > n) exit
         tokens = 0_I4P
         start = i
      endif
      call longest_match(u, n, i, probes, head, chain, best, best_distance)
      if (n - i + 1_I4P >= MIN_MATCH) call insert(u, i, head, chain)
      tokens = tokens + 1_I4P
      if (best >= MIN_MATCH) then
         length(tokens) = best
         distance(tokens) = best_distance
         if (probes > 1_I4P) then
            do j = i + 1_I4P, min(i + best - 1_I4P, n - MIN_MATCH + 1_I4P)
               call insert(u, j, head, chain)
            enddo
         endif
         i = i + best
      else
         length(tokens) = u(i)
         distance(tokens) = 0_I4P
         i = i + 1_I4P
      endif
   enddo
   call flush_bits(w)
   call put_adler32(w, u, n)
   stream = w%bytes(1:w%used)
   endfunction deflate

   ! private procedures
   pure function hash4(u, p) result(h)
   !< Hash of the four bytes at `p`.
   integer(I4P), intent(in) :: u(:) !< Data, 0..255, four bytes past its end.
   integer(I4P), intent(in) :: p    !< Position.
   integer(I4P)             :: h    !< Hash.
   integer(I8P)             :: v    !< The bytes as one integer.

   v = int(u(p), I8P) + 256_I8P * int(u(p + 1_I4P), I8P) + 65536_I8P * int(u(p + 2_I4P), I8P) + &
       16777216_I8P * int(u(p + 3_I4P), I8P)
   ! a multiplier below 2**31: the product of a 32-bit value never overflows a 64-bit integer
   h = int(iand(shiftr(iand(v * 1597334677_I8P, 4294967295_I8P), 32_I4P - HASH_BITS), int(HASH_SIZE - 1_I4P, I8P)), I4P)
   endfunction hash4

   pure subroutine insert(u, p, head, chain)
   !< Index position `p` under the hash of its four bytes.
   integer(I4P), intent(in)    :: u(:)          !< Data.
   integer(I4P), intent(in)    :: p             !< Position.
   integer(I4P), intent(inout) :: head(0:)      !< Hash heads.
   integer(I4P), intent(inout) :: chain(0:)     !< Chains.
   integer(I4P)                :: h             !< Hash.

   h = hash4(u, p)
   chain(iand(p, WINDOW - 1_I4P)) = head(h)
   head(h) = p
   endsubroutine insert

   pure subroutine longest_match(u, n, p, probes, head, chain, best, best_distance)
   !< The longest earlier match of the bytes at `p` within the window, through at most `probes` chain links.
   integer(I4P), intent(in)  :: u(:)          !< Data.
   integer(I4P), intent(in)  :: n             !< Data size.
   integer(I4P), intent(in)  :: p             !< Position.
   integer(I4P), intent(in)  :: probes        !< Links followed at most.
   integer(I4P), intent(in)  :: head(0:)      !< Hash heads.
   integer(I4P), intent(in)  :: chain(0:)     !< Chains.
   integer(I4P), intent(out) :: best          !< Match length, 0 for none.
   integer(I4P), intent(out) :: best_distance !< Its distance.
   integer(I4P)              :: q             !< Candidate.
   integer(I4P)              :: l             !< Its match length.
   integer(I4P)              :: limit         !< Longest match possible here.
   integer(I4P)              :: left          !< Probes left.
   integer(I4P)              :: next          !< Next candidate.

   best = 0_I4P
   best_distance = 0_I4P
   limit = min(MAX_MATCH, n - p + 1_I4P)
   if (limit < MIN_MATCH) return
   q = head(hash4(u, p))
   left = probes
   do while (q > 0_I4P)
      if (p - q > WINDOW - MAX_MATCH) exit
      if (u(q + best) == u(p + best) .or. best == 0_I4P) then
         l = 0_I4P
         do while (l < limit)
            if (u(q + l) /= u(p + l)) exit
            l = l + 1_I4P
         enddo
         if (l > best) then
            best = l
            best_distance = p - q
            if (l >= limit) exit
         endif
      endif
      left = left - 1_I4P
      if (left <= 0_I4P) exit
      next = chain(iand(q, WINDOW - 1_I4P))
      if (next >= q) exit
      q = next
   enddo
   if (best < MIN_MATCH) best = 0_I4P
   endsubroutine longest_match

   pure subroutine put_block(w, u, first, last, length, distance, tokens, final)
   !< Code the tokens of the data `u(first:last)` as one block, dynamic Huffman or stored, whichever is smaller.
   type(bit_writer), intent(inout) :: w           !< Output.
   integer(I4P),     intent(in)    :: u(:)        !< Data.
   integer(I4P),     intent(in)    :: first       !< First byte of the block.
   integer(I4P),     intent(in)    :: last        !< Last byte.
   integer(I4P),     intent(in)    :: length(:)   !< Tokens' literal or length.
   integer(I4P),     intent(in)    :: distance(:) !< Tokens' distance, 0 for a literal.
   integer(I4P),     intent(in)    :: tokens      !< Tokens.
   logical,          intent(in)    :: final       !< The last block.
   integer(I4P)                    :: lfreq(0:285) !< Literal/length frequencies.
   integer(I4P)                    :: dfreq(0:29) !< Distance frequencies.
   integer(I4P)                    :: llen(0:285) !< Literal/length code lengths.
   integer(I4P)                    :: dlen(0:29)  !< Distance code lengths.
   integer(I4P)                    :: lcode(0:285) !< Literal/length codes, bit reversed.
   integer(I4P)                    :: dcode(0:29) !< Distance codes, bit reversed.
   integer(I4P)                    :: rle(0:315)  !< Run-length coded code lengths: symbols 0..18.
   integer(I4P)                    :: rle_extra(0:315) !< Their extra bits.
   integer(I4P)                    :: nrle        !< Symbols in rle.
   integer(I4P)                    :: cfreq(0:18) !< Code length code frequencies.
   integer(I4P)                    :: clen(0:18)  !< Code length code lengths.
   integer(I4P)                    :: ccode(0:18) !< Code length codes.
   integer(I4P)                    :: nl          !< Literal/length codes sent.
   integer(I4P)                    :: nd          !< Distance codes sent.
   integer(I4P)                    :: nc          !< Code length codes sent.
   integer(I8P)                    :: dynamic_bits !< Size of the dynamic block.
   integer(I8P)                    :: stored_bits !< Size of the stored blocks.
   integer(I4P)                    :: k           !< Counter.
   integer(I4P)                    :: s           !< Symbol.

   lfreq = 0_I4P
   dfreq = 0_I4P
   do k = 1_I4P, tokens
      if (distance(k) == 0_I4P) then
         lfreq(length(k)) = lfreq(length(k)) + 1_I4P
      else
         s = length_symbol(length(k))
         lfreq(257_I4P + s) = lfreq(257_I4P + s) + 1_I4P
         s = distance_symbol(distance(k))
         dfreq(s) = dfreq(s) + 1_I4P
      endif
   enddo
   lfreq(256) = 1_I4P
   call code_lengths(lfreq, 15_I4P, llen)
   if (all(dfreq == 0_I4P)) dfreq(0) = 1_I4P
   call code_lengths(dfreq, 15_I4P, dlen)
   nl = 286_I4P
   do while (nl > 257_I4P .and. llen(nl - 1_I4P) == 0_I4P)
      nl = nl - 1_I4P
   enddo
   nd = 30_I4P
   do while (nd > 1_I4P .and. dlen(nd - 1_I4P) == 0_I4P)
      nd = nd - 1_I4P
   enddo
   call run_lengths([llen(0:nl - 1_I4P), dlen(0:nd - 1_I4P)], rle, rle_extra, nrle)
   cfreq = 0_I4P
   do k = 0_I4P, nrle - 1_I4P
      cfreq(rle(k)) = cfreq(rle(k)) + 1_I4P
   enddo
   call code_lengths(cfreq, 7_I4P, clen)
   nc = 19_I4P
   do while (nc > 4_I4P .and. clen(ORDER(nc - 1_I4P)) == 0_I4P)
      nc = nc - 1_I4P
   enddo
   ! the sizes of both forms, in bits
   dynamic_bits = 3_I8P + 14_I8P + 3_I8P * nc
   do k = 0_I4P, nrle - 1_I4P
      dynamic_bits = dynamic_bits + clen(rle(k)) + merge(2_I8P, merge(3_I8P, merge(7_I8P, 0_I8P, rle(k) == 18_I4P), &
                                                        rle(k) == 17_I4P), rle(k) == 16_I4P)
   enddo
   do k = 0_I4P, 285_I4P
      dynamic_bits = dynamic_bits + int(lfreq(k), I8P) * llen(k)
   enddo
   do k = 0_I4P, 28_I4P
      dynamic_bits = dynamic_bits + int(lfreq(257_I4P + k), I8P) * LENGTH_EXTRA(k)
   enddo
   do k = 0_I4P, 29_I4P
      dynamic_bits = dynamic_bits + int(dfreq(k), I8P) * (dlen(k) + DISTANCE_EXTRA(k))
   enddo
   stored_bits = 8_I8P * (int(last - first + 1_I4P, I8P) + 5_I8P * max(1_I8P, (int(last - first + 1_I4P, I8P) + &
                                                                                65534_I8P) / 65535_I8P)) + 10_I8P
   if (stored_bits < dynamic_bits) then
      call put_stored(w, u, first, last, final)
      return
   endif
   call huffman_codes(llen, lcode)
   call huffman_codes(dlen, dcode)
   call huffman_codes(clen, ccode)
   call put_bits(w, merge(1_I4P, 0_I4P, final), 1_I4P)
   call put_bits(w, 2_I4P, 2_I4P)
   call put_bits(w, nl - 257_I4P, 5_I4P)
   call put_bits(w, nd - 1_I4P, 5_I4P)
   call put_bits(w, nc - 4_I4P, 4_I4P)
   do k = 0_I4P, nc - 1_I4P
      call put_bits(w, clen(ORDER(k)), 3_I4P)
   enddo
   do k = 0_I4P, nrle - 1_I4P
      call put_bits(w, ccode(rle(k)), clen(rle(k)))
      select case (rle(k))
      case (16_I4P)
         call put_bits(w, rle_extra(k), 2_I4P)
      case (17_I4P)
         call put_bits(w, rle_extra(k), 3_I4P)
      case (18_I4P)
         call put_bits(w, rle_extra(k), 7_I4P)
      endselect
   enddo
   do k = 1_I4P, tokens
      if (distance(k) == 0_I4P) then
         call put_bits(w, lcode(length(k)), llen(length(k)))
      else
         s = length_symbol(length(k))
         call put_bits(w, lcode(257_I4P + s), llen(257_I4P + s))
         if (LENGTH_EXTRA(s) > 0_I4P) call put_bits(w, length(k) - LENGTH_BASE(s), LENGTH_EXTRA(s))
         s = distance_symbol(distance(k))
         call put_bits(w, dcode(s), dlen(s))
         if (DISTANCE_EXTRA(s) > 0_I4P) call put_bits(w, distance(k) - DISTANCE_BASE(s), DISTANCE_EXTRA(s))
      endif
   enddo
   call put_bits(w, lcode(256), llen(256))
   endsubroutine put_block

   pure subroutine put_stored(w, u, first, last, final)
   !< The bytes `u(first:last)` as stored blocks of at most 65535 bytes.
   type(bit_writer), intent(inout) :: w     !< Output.
   integer(I4P),     intent(in)    :: u(:)  !< Data.
   integer(I4P),     intent(in)    :: first !< First byte.
   integer(I4P),     intent(in)    :: last  !< Last byte.
   logical,          intent(in)    :: final !< The last block of the stream.
   integer(I4P)                    :: p     !< Next byte.
   integer(I4P)                    :: m     !< Bytes of this block.
   integer(I4P)                    :: k     !< Counter.

   p = first
   do
      m = min(65535_I4P, last - p + 1_I4P)
      call put_bits(w, merge(1_I4P, 0_I4P, final .and. p + m > last), 1_I4P)
      call put_bits(w, 0_I4P, 2_I4P)
      call flush_bits(w)
      call put_byte(w, iand(m, 255_I4P))
      call put_byte(w, shiftr(m, 8))
      call put_byte(w, iand(not(m), 255_I4P))
      call put_byte(w, iand(shiftr(not(m), 8), 255_I4P))
      do k = p, p + m - 1_I4P
         call put_byte(w, u(k))
      enddo
      p = p + m
      if (p > last) exit
   enddo
   endsubroutine put_stored

   pure subroutine run_lengths(lengths, symbol, extra, count)
   !< The code lengths `lengths` run-length coded with the symbols 0..18 of RFC 1951 (16 repeats the previous length
   !< 3-6 times, 17 and 18 a zero 3-10 and 11-138 times).
   integer(I4P), intent(in)  :: lengths(:) !< Code lengths.
   integer(I4P), intent(out) :: symbol(0:) !< Symbols.
   integer(I4P), intent(out) :: extra(0:)  !< Their extra bits' values.
   integer(I4P), intent(out) :: count      !< Symbols.
   integer(I4P)              :: i          !< Position.
   integer(I4P)              :: run        !< Equal lengths from i.
   integer(I4P)              :: r          !< Repeats coded.

   count = 0_I4P
   i = 1_I4P
   do while (i <= size(lengths, kind=I4P))
      run = 1_I4P
      do while (i + run <= size(lengths, kind=I4P))
         if (lengths(i + run) /= lengths(i)) exit
         run = run + 1_I4P
      enddo
      if (lengths(i) == 0_I4P .and. run >= 3_I4P) then
         r = min(run, 138_I4P)
         if (r >= 11_I4P) then
            call add_symbol(symbol, extra, count, 18_I4P, r - 11_I4P)
         else
            call add_symbol(symbol, extra, count, 17_I4P, r - 3_I4P)
         endif
         i = i + r
      elseif (run >= 4_I4P) then
         call add_symbol(symbol, extra, count, lengths(i), 0_I4P)
         r = min(run - 1_I4P, 6_I4P)
         call add_symbol(symbol, extra, count, 16_I4P, r - 3_I4P)
         i = i + 1_I4P + r
      else
         call add_symbol(symbol, extra, count, lengths(i), 0_I4P)
         i = i + 1_I4P
      endif
   enddo
   endsubroutine run_lengths

   pure subroutine add_symbol(symbol, extra, count, s, e)
   !< Append the code length symbol `s` with the value `e` of its extra bits.
   integer(I4P), intent(inout) :: symbol(0:) !< Symbols.
   integer(I4P), intent(inout) :: extra(0:)  !< Extra values.
   integer(I4P), intent(inout) :: count      !< Symbols.
   integer(I4P), intent(in)    :: s          !< Symbol.
   integer(I4P), intent(in)    :: e          !< Extra value.

   symbol(count) = s
   extra(count) = e
   count = count + 1_I4P
   endsubroutine add_symbol

   pure subroutine code_lengths(frequency, limit, length)
   !< Huffman code lengths of the symbols of `frequency`, none longer than `limit` (the frequencies flattened until
   !< the tree fits); a lone symbol gets length 1, as the decoders want two codes at least. The tree is built by the
   !< two-queue method: the leaves sorted by weight, the inner nodes in the order they are made (their weights never
   !< decrease), the two lightest of both queues merged at each step. (A search of the lightest two in a list swapped
   !< in place was miscompiled by nvfortran 26.9 at -O2: some lengths one short, codes no decoder accepts.)
   integer(I4P), intent(in)  :: frequency(0:) !< Frequencies, 0 for an unused symbol.
   integer(I4P), intent(in)  :: limit         !< Longest code.
   integer(I4P), intent(out) :: length(0:)    !< Code lengths, 0 for an unused symbol.
   integer(I4P), allocatable :: leaf(:)       !< Used symbols, sorted by weight.
   integer(I4P), allocatable :: weight(:)     !< Node weights: symbols 0..n-1, then inner nodes.
   integer(I4P), allocatable :: parent(:)     !< Node parents, -1 for the root.
   integer(I4P), allocatable :: level(:)      !< Node depths.
   integer(I4P), allocatable :: f(:)          !< Frequencies being flattened.
   integer(I4P)              :: n             !< Symbols.
   integer(I4P)              :: used          !< Used symbols.
   integer(I4P)              :: nodes         !< Next inner node.
   integer(I4P)              :: next_leaf     !< Head of the leaf queue (index into leaf).
   integer(I4P)              :: next_inner    !< Head of the inner node queue (node number).
   integer(I4P)              :: pick(2)       !< The two nodes merged.
   integer(I4P)              :: m             !< Pick counter.
   integer(I4P)              :: k             !< Counter.
   integer(I4P)              :: q             !< Node.
   integer(I4P)              :: t             !< Sort key.
   integer(I4P)              :: deepest       !< Longest code.

   n = size(frequency, kind=I4P)
   allocate(leaf(n), weight(0:2_I4P * n), parent(0:2_I4P * n), level(0:2_I4P * n), f(0:n - 1_I4P))
   do k = 0_I4P, n - 1_I4P
      f(k) = frequency(k)
   enddo
   do
      do k = 0_I4P, n - 1_I4P
         length(k) = 0_I4P
      enddo
      used = 0_I4P
      do k = 0_I4P, n - 1_I4P
         if (f(k) > 0_I4P) then
            used = used + 1_I4P
            leaf(used) = k
            weight(k) = f(k)
         endif
      enddo
      if (used == 0_I4P) return
      if (used == 1_I4P) then
         length(leaf(1)) = 1_I4P
         return
      endif
      ! insertion sort of the leaves by weight, ties by symbol (the same tree on every compiler)
      do k = 2_I4P, used
         t = leaf(k)
         q = k - 1_I4P
         do while (q >= 1_I4P)
            if (weight(leaf(q)) <= weight(t)) exit
            leaf(q + 1_I4P) = leaf(q)
            q = q - 1_I4P
         enddo
         leaf(q + 1_I4P) = t
      enddo
      do k = 0_I4P, 2_I4P * n
         parent(k) = -1_I4P
      enddo
      nodes = n
      next_leaf = 1_I4P
      next_inner = n
      do k = 1_I4P, used - 1_I4P
         do m = 1_I4P, 2_I4P
            if (next_leaf <= used .and. next_inner < nodes) then
               if (weight(leaf(next_leaf)) <= weight(next_inner)) then
                  pick(m) = leaf(next_leaf)
                  next_leaf = next_leaf + 1_I4P
               else
                  pick(m) = next_inner
                  next_inner = next_inner + 1_I4P
               endif
            elseif (next_leaf <= used) then
               pick(m) = leaf(next_leaf)
               next_leaf = next_leaf + 1_I4P
            else
               pick(m) = next_inner
               next_inner = next_inner + 1_I4P
            endif
         enddo
         weight(nodes) = weight(pick(1)) + weight(pick(2))
         parent(pick(1)) = nodes
         parent(pick(2)) = nodes
         nodes = nodes + 1_I4P
      enddo
      ! depths from the root down: a parent is made after its children
      level(nodes - 1_I4P) = 0_I4P
      do q = nodes - 2_I4P, 0_I4P, -1_I4P
         if (parent(q) >= 0_I4P) level(q) = level(parent(q)) + 1_I4P
      enddo
      deepest = 0_I4P
      do k = 1_I4P, used
         length(leaf(k)) = level(leaf(k))
         deepest = max(deepest, level(leaf(k)))
      enddo
      if (deepest <= limit) return
      do k = 0_I4P, n - 1_I4P
         if (f(k) > 0_I4P) f(k) = f(k) / 2_I4P + 1_I4P
      enddo
   enddo
   endsubroutine code_lengths

   pure subroutine huffman_codes(length, code)
   !< The canonical Huffman codes of the code lengths `length` (RFC 1951 3.2.2), bit reversed for the writer.
   integer(I4P), intent(in)  :: length(0:) !< Code lengths.
   integer(I4P), intent(out) :: code(0:)   !< Codes, bit reversed.
   integer(I4P)              :: count(0:15) !< Codes of each length.
   integer(I4P)              :: next(0:15) !< Next code of each length.
   integer(I4P)              :: k          !< Symbol.
   integer(I4P)              :: b          !< Bit length.
   integer(I4P)              :: c          !< Code.
   integer(I4P)              :: r          !< Reversed code.

   count = 0_I4P
   do k = 0_I4P, ubound(length, 1, kind=I4P)
      count(length(k)) = count(length(k)) + 1_I4P
   enddo
   count(0) = 0_I4P
   c = 0_I4P
   next = 0_I4P
   do b = 1_I4P, 15_I4P
      c = (c + count(b - 1_I4P)) * 2_I4P
      next(b) = c
   enddo
   do k = 0_I4P, ubound(length, 1, kind=I4P)
      code(k) = 0_I4P
      if (length(k) == 0_I4P) cycle
      c = next(length(k))
      next(length(k)) = c + 1_I4P
      r = 0_I4P
      do b = 1_I4P, length(k)
         r = ior(shiftl(r, 1), iand(c, 1_I4P))
         c = shiftr(c, 1)
      enddo
      code(k) = r
   enddo
   endsubroutine huffman_codes

   pure function length_symbol(l) result(s)
   !< Length symbol (0..28, as 257 + s) of the match length `l` (3..258).
   integer(I4P), intent(in) :: l !< Match length.
   integer(I4P)             :: s !< Symbol.
   integer(I4P)             :: b !< Highest set bit of `l - 3`.

   if (l == 258_I4P) then
      s = 28_I4P
   elseif (l < 11_I4P) then
      s = l - 3_I4P
   else
      ! four symbols a power of two, told apart by the two bits below the highest
      b = bit_size(l) - 1_I4P - leadz(l - 3_I4P)
      s = 4_I4P * (b - 1_I4P) + iand(shiftr(l - 3_I4P, b - 2_I4P), 3_I4P)
   endif
   endfunction length_symbol

   pure function distance_symbol(d) result(s)
   !< Distance symbol (0..29) of the match distance `d` (1..32768).
   integer(I4P), intent(in) :: d !< Distance.
   integer(I4P)             :: s !< Symbol.
   integer(I4P)             :: b !< Highest set bit of `d - 1`.

   if (d < 5_I4P) then
      s = d - 1_I4P
   else
      ! two symbols a power of two, told apart by the bit below the highest
      b = bit_size(d) - 1_I4P - leadz(d - 1_I4P)
      s = 2_I4P * b + iand(shiftr(d - 1_I4P, b - 1_I4P), 1_I4P)
   endif
   endfunction distance_symbol

   pure subroutine put_bits(w, value, count)
   !< Append the `count` (at most 16) low bits of `value`, least significant first; written four bytes at a time.
   type(bit_writer), intent(inout) :: w     !< Output.
   integer(I4P),     intent(in)    :: value !< Bits.
   integer(I4P),     intent(in)    :: count !< How many.
   integer(I4P)                    :: k     !< Byte.
   integer(I4P)                    :: v     !< Its value.

   w%buffer = ior(w%buffer, shiftl(iand(int(value, I8P), shiftl(1_I8P, count) - 1_I8P), w%bits))
   w%bits = w%bits + count
   if (w%bits >= 32_I4P) then
      if (w%used + 4_I4P > size(w%bytes, kind=I4P)) call grow(w)
      do k = 1_I4P, 4_I4P
         v = int(iand(w%buffer, 255_I8P), I4P)
         w%bytes(w%used + k) = int(v - merge(256_I4P, 0_I4P, v > 127_I4P), I1P)
         w%buffer = shiftr(w%buffer, 8)
      enddo
      w%used = w%used + 4_I4P
      w%bits = w%bits - 32_I4P
   endif
   endsubroutine put_bits

   pure subroutine flush_bits(w)
   !< Write the bits held, the last byte completed with zero bits.
   type(bit_writer), intent(inout) :: w !< Output.

   do while (w%bits > 0_I4P)
      call put_byte(w, int(iand(w%buffer, 255_I8P), I4P))
      w%buffer = shiftr(w%buffer, 8)
      w%bits = w%bits - 8_I4P
   enddo
   w%buffer = 0_I8P
   w%bits = 0_I4P
   endsubroutine flush_bits

   pure subroutine grow(w)
   !< Double the output's room.
   type(bit_writer), intent(inout) :: w         !< Output.
   integer(I1P), allocatable       :: bigger(:) !< Grown output.

   allocate(bigger(2_I4P * size(w%bytes, kind=I4P)))
   bigger(1:w%used) = w%bytes(1:w%used)
   call move_alloc(bigger, w%bytes)
   endsubroutine grow

   pure subroutine put_byte(w, v)
   !< Append the byte `v` (0..255), growing the output when full; only where no bit is held.
   type(bit_writer), intent(inout) :: w      !< Output.
   integer(I4P),     intent(in)    :: v      !< Byte.

   if (w%used == size(w%bytes, kind=I4P)) call grow(w)
   w%used = w%used + 1_I4P
   w%bytes(w%used) = int(v - merge(256_I4P, 0_I4P, v > 127_I4P), I1P)
   endsubroutine put_byte

   pure subroutine put_adler32(w, u, n)
   !< Append the Adler-32 of `u(1:n)`, big-endian.
   type(bit_writer), intent(inout) :: w    !< Output.
   integer(I4P),     intent(in)    :: u(:) !< Data, 0..255.
   integer(I4P),     intent(in)    :: n    !< Data size.
   integer(I8P)                    :: a    !< Byte sum.
   integer(I8P)                    :: b    !< Sum of the byte sums.
   integer(I4P)                    :: i    !< Position.

   a = 1_I8P
   b = 0_I8P
   do i = 1_I4P, n
      a = a + u(i)
      b = b + a
      if (iand(i, 4095_I4P) == 0_I4P) then
         a = modulo(a, 65521_I8P)
         b = modulo(b, 65521_I8P)
      endif
   enddo
   a = modulo(a, 65521_I8P)
   b = modulo(b, 65521_I8P)
   call put_byte(w, int(shiftr(b, 8), I4P))
   call put_byte(w, int(iand(b, 255_I8P), I4P))
   call put_byte(w, int(shiftr(a, 8), I4P))
   call put_byte(w, int(iand(a, 255_I8P), I4P))
   endsubroutine put_adler32
endmodule foresight_deflate
