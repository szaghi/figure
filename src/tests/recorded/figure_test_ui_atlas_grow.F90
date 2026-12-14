!< figure_test_ui_atlas_grow, the font atlas grown in the middle of frames: B's draw data, textures and pictures, recorded.
program figure_test_ui_atlas_grow
!< figure_test_ui_atlas_grow, the font atlas grown in the middle of frames: B's draw data, textures and pictures, recorded.
!<
!< szaghi/figure#15 P17, G3 H9, P27 (K12): implementation B checked against the values recorded from B where it equalled
!< Dear ImGui's bit for bit (figure_test_expect, src/tests/data/sbs). B's context of the test's own (no application:
!< its atlas holds only ProggyClean, added from B's embedded copy by `atlas_add_font_default_bitmap`, as Dear ImGui's
!< `AddFontDefaultBitmap` with figure_native.cpp's template) builds frames: a window, a text at the base size, then
!< texts at new sizes (each glyph of 95 characters, so the atlas has to grow) through `ui_text` (the glyphs loaded when
!< the text is measured) and through `ui_render_text` (no measuring: the glyphs loaded while the text is drawn),
!< separators drawn after them (the white pixel's coordinates after the growth), the frames repeated once the atlas
!< holds every size.
!<
!< After each frame: its draw data (`f<n> frame`: lists, commands, indices, vertices with their texture coordinates, to
!< the bit), the texture each command samples (`command textures`: the commands written before a growth keep the old
!< texture, those after it the new one), every texture sampled (the replaced ones still there: size, and its bytes by
!< a 64-bit digest); the last frame's picture drawn by figure_render_cpu. The test asks that textures were replaced in
!< the middle of frames, by measured texts and by texts drawn directly, and that some frame drew from two textures.
!<
!< G3 H9: the textures' protocol after each frame, B's atlas textures by creation (`texture <k> before ack`): their
!< ids, statuses, sizes, frames unused, update rectangles and renderer ids. The requests are then answered as FIGURE's
!< headless back end answers them (`atlas_textures_ack`), except after frame 4 (a texture made and replaced before any
!< answer, freed without one), and the textures checked again (`after ack`). The test asks that the textures were seen
!< in every status (to create, to update, to destroy, OK, destroyed) and with some update rectangles.
use, intrinsic :: iso_c_binding, only : c_associated, c_f_pointer, c_float, c_int8_t, c_ptr
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, output_unit
use figure_cimgui_enums, only : ImGuiWindowFlags_NoDecoration, ImGuiWindowFlags_NoDocking
use figure_render, only : render_frame
use figure_render_cpu, only : cpu_renderer
use figure_test_expect, only : expect, expect_done, expect_drawdata, expect_picture
use figure_ui_atlas, only : font_config, atlas_init, atlas_add_font_default_bitmap, atlas_texture_data, &
                            atlas_textures_ack, ATLAS_MAX_TEXTURES
use figure_ui_context, only : ui_context
use figure_ui_render, only : ui_render, ui_set_font, ui_render_text
use figure_ui_widgets, only : ui_text, ui_separator
use figure_ui_window, only : ui_new_frame, ui_end_frame, ui_begin, ui_end, ui_set_next_window_pos, &
                             ui_set_next_window_size

implicit none

integer(int32), parameter :: W = 1024_int32          !< Display width [pixels].
integer(int32), parameter :: H = 1024_int32          !< Display height [pixels].
integer(int32), parameter :: NF = 7_int32            !< Frames.
integer(int32), parameter :: MAXTEX = 64_int32       !< Textures checked in a frame at most.
real(c_float),  parameter :: BASE = 13.0_c_float     !< The base font size [pixels].
real(c_float),  parameter :: DT = 1.0_c_float / 60.0_c_float !< Frame time [s].
real(c_float),  parameter :: TEXT_SIZES(5) = [18.0_c_float, 24.0_c_float, 30.0_c_float, 38.0_c_float, &
                                              46.0_c_float] !< Sizes of the measured texts.
real(c_float),  parameter :: DRAW_SIZES(4) = [55.0_c_float, 64.0_c_float, 72.0_c_float, 84.0_c_float] !< Sizes of the
                                                                                                        !< drawn texts.
type(ui_context), target  :: ctx                     !< B's context.
type(render_frame)        :: bframe                  !< B's frame.
type(cpu_renderer)        :: cpu                     !< The CPU renderer.
character(len=:), allocatable :: glyphs              !< The text drawn at each size: 95 characters on 3 lines.
integer(int32)            :: bf                      !< B's font.
integer(int32)            :: grow_measured = 0_int32 !< Texture replacements while texts were measured.
integer(int32)            :: grow_drawn = 0_int32    !< ... while texts were drawn.
integer(int32)            :: frames_two_tex = 0_int32 !< Frames drawing from two textures or more.
integer(int32)            :: nstatus(0:4) = 0_int32  !< Textures seen in each status (`ImTextureStatus`).
integer(int64)            :: nrects = 0_int64        !< Update rectangles checked.
integer(int32)            :: f                       !< Frame.
logical                   :: ok                      !< Passed.
logical                   :: ok_e                    !< The recorded checks passed.

call setup()
do f = 1_int32, NF
   call ui_new_frame(ctx, DT)
   if (f == 1_int32) call expect('base font size', ctx%font_size)
   call scene(f)
   call ui_end_frame(ctx)
   call ui_render(ctx, bframe)
   call check(f)
   call check_protocol(f, 'before ack')
   if (f /= 4_int32) then ! the requests answered as the headless back end answers them
      call atlas_textures_ack(ctx%atlas)
      call check_protocol(f, 'after ack') ! the answers: OK, destroyed
   endif
enddo
call expect_done(ok_e)
write(output_unit, '(A,I0,A,I0,A,I0)') 'figure_test_ui_atlas_grow: textures replaced while measuring ', &
   grow_measured, ', while drawing ', grow_drawn, '; frames drawing from two textures or more ', frames_two_tex
write(output_unit, '(A,5(1X,I0),A,I0)') 'figure_test_ui_atlas_grow: textures seen by status (OK, Destroyed, ' // &
   'WantCreate, WantUpdates, WantDestroy)', nstatus, '; update rectangles checked ', nrects
ok = ok_e .and. grow_measured > 0_int32 .and. grow_drawn > 0_int32 .and. frames_two_tex > 1_int32 .and. &
     all(nstatus > 0_int32) .and. nrects > 0_int64
write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
if (.not. ok) error stop 1

contains
   subroutine setup()
   !< B's context: ProggyClean from its own copy with figure_native.cpp's template, the display; the text of every
   !< size.
   type(font_config)          :: tpl        !< B's template.
   integer(int32)             :: k          !< Counter.
   character(len=97)          :: buf        !< The text, built.

   buf = ''
   do k = 0_int32, 94_int32
      buf(k + 1_int32 + k / 32_int32:k + 1_int32 + k / 32_int32) = achar(32_int32 + k)
      if (mod(k, 32_int32) == 31_int32) buf(k + 2_int32 + k / 32_int32:k + 2_int32 + k / 32_int32) = achar(10)
   enddo
   glyphs = buf(1:97)
   ctx%display_size = [real(W, c_float), real(H, c_float)]
   call atlas_init(ctx%atlas)
   tpl = font_config()
   tpl%glyph_max_advance_x = 1.0e30_c_float
   tpl%size_pixels = BASE
   bf = atlas_add_font_default_bitmap(ctx%atlas, tpl)
   if (bf == 0_int32) error stop 'figure_test_ui_atlas_grow: B did not add ProggyClean'
   call ui_set_font(ctx, bf, BASE)
   endsubroutine setup

   subroutine scene(f)
   !< Frame f's UI.
   integer(int32), intent(in) :: f    !< Frame.
   logical                    :: vb   !< The window shown.
   integer(int32)             :: k    !< Counter.
   integer(int32)             :: fl   !< Window flags.

   fl = ior(ImGuiWindowFlags_NoDecoration, ImGuiWindowFlags_NoDocking)
   call ui_set_next_window_pos(ctx, 0.0_c_float, 0.0_c_float)
   call ui_set_next_window_size(ctx, real(W, c_float), real(H, c_float))
   vb = ui_begin(ctx, 'grow', fl)
   call ui_text(ctx, 'Frame ' // achar(48 + f) // ': the base size, drawn before the atlas grows')
   select case (f)
   case (2_int32)
      call measured(1_int32, 2_int32)
   case (3_int32)
      call measured(3_int32, 5_int32)
   case (4_int32)
      call drawn(1_int32, 2_int32, 420.0_c_float, 3.1_c_float)
   case (5_int32)
      call drawn(3_int32, 4_int32, 420.0_c_float, 3.1_c_float)
   case (6_int32, 7_int32)
      call measured(1_int32, 5_int32)
      call drawn(1_int32, 4_int32, 600.0_c_float, 0.5_c_float)
   endselect
   do k = 1_int32, 2_int32
      call ui_separator(ctx)
   enddo
   call ui_text(ctx, 'The base size again, after the growth')
   call ui_end(ctx)
   call expect('f' // itoa(f) // ' window shown', vb)
   endsubroutine scene

   subroutine measured(k0, k1)
   !< Texts at sizes TEXT_SIZES(k0:k1), each followed by a separator: their glyphs loaded when they are measured.
   integer(int32), intent(in) :: k0, k1 !< Sizes.
   integer(int32)             :: k      !< Counter.
   integer(int64)             :: v      !< The texture version before.

   do k = k0, k1
      call ui_set_font(ctx, bf, TEXT_SIZES(k))
      v = ctx%atlas%tex_version
      call ui_text(ctx, glyphs)
      if (ctx%atlas%tex_version /= v) grow_measured = grow_measured + 1_int32
      call ui_separator(ctx)
      call ui_set_font(ctx, bf, BASE)
   enddo
   endsubroutine measured

   subroutine drawn(k0, k1, y0, step)
   !< Texts at sizes DRAW_SIZES(k0:k1) drawn by `ui_render_text` from y0 down, `step` sizes apart (no measuring: their
   !< glyphs loaded while they are drawn).
   integer(int32), intent(in) :: k0, k1 !< Sizes.
   real(c_float),  intent(in) :: y0     !< First text's top [pixels].
   real(c_float),  intent(in) :: step   !< Sizes from a text's top to the next one's.
   integer(int32)             :: k      !< Counter.
   integer(int64)             :: v      !< The texture version before.
   real(c_float)              :: y      !< A text's top.

   y = y0
   do k = k0, k1
      call ui_set_font(ctx, bf, DRAW_SIZES(k))
      v = ctx%atlas%tex_version
      call ui_render_text(ctx, 8.5_c_float, y, glyphs, .false.)
      if (ctx%atlas%tex_version /= v) grow_drawn = grow_drawn + 1_int32
      call ui_set_font(ctx, bf, BASE)
      y = y + step * DRAW_SIZES(k)
   enddo
   endsubroutine drawn

   function itoa(i) result(s)
   !< An integer as text.
   integer(int32), intent(in)    :: i   !< Value.
   character(len=:), allocatable :: s   !< Text.
   character(len=16)             :: buf !< Buffer.

   write(buf, '(I0)') i
   s = trim(buf)
   endfunction itoa

   function b_uid(p) result(id)
   !< A texture's `unique_id` (0 for none).
   type(c_ptr), intent(in)           :: p  !< Its record's address.
   integer(int32)                    :: id !< Its id.
   type(atlas_texture_data), pointer :: t  !< The texture.

   id = 0_int32
   if (.not. c_associated(p)) return
   call c_f_pointer(p, t)
   id = t%unique_id
   endfunction b_uid

   subroutine check(f)
   !< Frame f's draw data, the textures its commands sample and, for the last frame, its picture.
   integer(int32), intent(in) :: f      !< Frame.
   integer(int32)             :: l, c, ntex, t, idb !< Counters, textures, id.
   type(c_ptr)                :: tdb(MAXTEX) !< The textures sampled.
   integer(int32)             :: cmd_tex(4096), ncmd_tex !< The textures of the frame's commands (their ids).
   integer(int8), allocatable :: rb(:)  !< Picture.
   logical                    :: seen   !< Texture already listed.

   call expect_drawdata('f' // itoa(f) // ' frame', bframe)
   ncmd_tex = 0_int32
   ntex = 0_int32
   do l = 1_int32, bframe%nlists
      associate(b => bframe%lists(l))
      do c = 1_int32, b%ncmd
         idb = b_uid(b%tex_data(c))
         if (ncmd_tex < size(cmd_tex, kind=int32)) then
            ncmd_tex = ncmd_tex + 1_int32
            cmd_tex(ncmd_tex) = idb
         endif
         seen = .false.
         do t = 1_int32, ntex
            if (c_associated(tdb(t), b%tex_data(c))) seen = .true.
         enddo
         if (.not. seen .and. ntex < MAXTEX .and. idb /= 0_int32) then
            ntex = ntex + 1_int32
            tdb(ntex) = b%tex_data(c)
         endif
      enddo
      endassociate
   enddo
   call expect('f' // itoa(f) // ' command textures', cmd_tex(1:ncmd_tex))
   if (ntex > 1_int32) frames_two_tex = frames_two_tex + 1_int32
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_atlas_grow: frame ', f, ', lists ', &
      bframe%nlists, ', textures sampled ', ntex, ', texture ', ctx%atlas%tex_w, ' x ', ctx%atlas%tex_h
   do t = 1_int32, ntex
      call check_texture(f, tdb(t))
   enddo
   if (f == NF) then
      allocate(rb(3 * W * H))
      call cpu%render(bframe, W, H, [0.1_c_float, 0.2_c_float, 0.3_c_float], rb)
      call expect_picture('last frame', rb, W, H)
   endif
   endsubroutine check

   subroutine check_protocol(f, phase)
   !< After frame f's Render, before or after the answers: B's atlas textures by creation.
   integer(int32),   intent(in)      :: f     !< Frame.
   character(len=*), intent(in)      :: phase !< Before or after the requests' answers.
   integer(int32)                    :: nb, k, j, r, slot !< Count, counters, rank, slot.
   type(atlas_texture_data), pointer :: tb    !< A texture.

   nb = count(ctx%atlas%tex(:)%unique_id > 0_int32)
   call expect('f' // itoa(f) // ' textures held ' // phase, nb)
   do k = 1_int32, nb
      slot = 0_int32
      do j = 1_int32, ATLAS_MAX_TEXTURES ! the k-th texture by creation
         if (ctx%atlas%tex(j)%unique_id <= 0_int32) cycle
         r = count(ctx%atlas%tex(:)%unique_id > 0_int32 .and. ctx%atlas%tex(:)%unique_id <= ctx%atlas%tex(j)%unique_id)
         if (r == k) slot = j
      enddo
      tb => ctx%atlas%tex(slot)
      call expect_protocol(f, phase, k, tb)
      if (tb%status >= 0_int32 .and. tb%status <= 4_int32) nstatus(tb%status) = nstatus(tb%status) + 1_int32
      nrects = nrects + int(tb%n_updates, int64)
      write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_atlas_grow: frame ', f, ' texture ', &
         tb%unique_id, ': status ', tb%status, ', frames unused ', tb%unused_frames, ', update rectangles ', tb%n_updates
   enddo
   endsubroutine check_protocol

   subroutine check_texture(f, pb)
   !< A texture sampled by frame f: its size and bytes.
   integer(int32), intent(in)        :: f  !< Frame.
   type(c_ptr),    intent(in)        :: pb !< The texture.
   type(atlas_texture_data), pointer :: tb !< The texture.

   call c_f_pointer(pb, tb)
   call expect('f' // itoa(f) // ' texture ' // itoa(tb%unique_id) // ': size', [tb%width, tb%height, tb%bpp])
   if (allocated(tb%pixels)) call expect('f' // itoa(f) // ' texture ' // itoa(tb%unique_id) // ': bytes', &
                                         bytes_digest(tb%pixels))
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_atlas_grow: frame ', f, ' samples texture ', &
      tb%unique_id, ', ', tb%width, ' x ', tb%height
   endsubroutine check_texture

   subroutine expect_protocol(f, phase, k, tb)
   !< B's k-th texture by creation after frame f's Render, before or after the answers, checked: its id, status, size,
   !< frames unused, update rectangles (`f<f> texture <k> <phase>`), its renderer id.
   integer(int32),           intent(in) :: f     !< Frame.
   character(len=*),         intent(in) :: phase !< Before or after the requests' answers.
   integer(int32),           intent(in) :: k     !< Rank by creation.
   type(atlas_texture_data), intent(in) :: tb    !< The texture.
   integer(int32), allocatable          :: v(:)  !< Values.
   integer(int32)                       :: j     !< Rectangle.

   allocate(v(6 + 4 * tb%n_updates))
   v(1:6) = [tb%unique_id, tb%status, tb%width, tb%height, tb%unused_frames, tb%n_updates]
   do j = 1_int32, tb%n_updates
      v(3 + 4 * j:6 + 4 * j) = tb%updates(:, j)
   enddo
   call expect('f' // itoa(f) // ' texture ' // itoa(k) // ' ' // phase, v)
   call expect('f' // itoa(f) // ' texture ' // itoa(k) // ' ' // phase // ': renderer id', tb%tex_id)
   endsubroutine expect_protocol

   function bytes_digest(px) result(s)
   !< A 64-bit FNV-1a digest of bytes (4 at a time as 32-bit words, the tail one by one), as 16 hexadecimal digits.
   integer(c_int8_t), intent(in) :: px(:) !< Bytes.
   character(len=16)             :: s     !< Digest.
   integer(int64), parameter     :: M32 = 4294967295_int64 !< 2**32 - 1.
   integer(int64), parameter     :: P = 435_int64          !< The FNV prime's low part (its high part: 2**40).
   integer(int64)                :: h(2), lo, hi, plo      !< State (high, low), halves, a product.
   integer(int64)                :: n, k                   !< Bytes, counter.
   integer(int32)                :: w                      !< Word.

   h = [3421674724_int64, 2216829733_int64]
   n = size(px, kind=int64)
   k = 1_int64
   do while (k <= n)
      if (k + 3_int64 <= n) then
         w = transfer(px(k:k + 3_int64), w)
         k = k + 4_int64
      else
         w = int(px(k), int32)
         k = k + 1_int64
      endif
      lo = ieor(h(2), iand(int(w, int64), M32))
      hi = h(1)
      plo = lo * P
      hi = iand(hi * P + ishft(plo, -32) + ishft(iand(lo, 16777215_int64), 8), M32)
      h = [hi, iand(plo, M32)]
   enddo
   write(s, '(Z8.8,Z8.8)') h(1), h(2)
   endfunction bytes_digest
endprogram figure_test_ui_atlas_grow
