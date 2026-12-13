!< figure_test_ui_atlas_grow, the font atlas grown in the middle of frames: B's draw data and pictures against Dear ImGui.
program figure_test_ui_atlas_grow
!< figure_test_ui_atlas_grow, the font atlas grown in the middle of frames: B's draw data and pictures against Dear ImGui.
!<
!< szaghi/figure#15 P17, Implementation B. A Dear ImGui context of the test's own (no application: its atlas holds
!< only ProggyClean, added by `AddFontDefaultBitmap`, the renderer's flags set as FIGURE's renderers set them) and B's
!< context (its atlas holds only ProggyClean, added from B's embedded copy by `atlas_add_font_default_bitmap`) build the
!< same frames: a window, a text at the base size, then texts at new sizes (each glyph of 95 characters, so the atlas
!< has to grow) through `Text` (the glyphs loaded when the text is measured) and through `RenderText` (no measuring:
!< the glyphs loaded while the text is drawn, Dear ImGui's retry), separators drawn after them (the white pixel's
!< coordinates after the growth), the frames repeated once the atlas holds every size. Both atlases start empty and
!< are asked for the same glyphs in the same order, so they pack them alike and grow at the same calls: the textures'
!< ids, sizes and pixels, and every texture coordinate, are compared bit for bit.
!<
!< After each frame the two frames' draw data are compared: the lists, each list's commands (clip rectangle, the
!< texture's id: the commands written before a growth keep the old texture, those after it the new one; vertex and
!< index offsets, counts), indices, vertices (position, texture coordinates and colour to the bit); every texture a
!< command samples (the replaced ones still there), size and bytes; then the pictures drawn by figure_render_cpu,
!< pixel by pixel (no channel may differ by more than 2). The test asks that textures were replaced in the middle of
!< frames, by measured texts and by texts drawn directly, and that some frame drew from two textures.
!<
!< G3 H9: the textures' protocol (`ImTextureData`'s status, renderer id, frames unused, update rectangles) after each
!< frame, Dear ImGui's `PlatformIO.Textures` against B's atlas textures by creation (`UniqueID` order): the same
!< textures, statuses, ids, frames unused and `Updates` lists, rectangle by rectangle. The requests are then answered
!< on both sides as FIGURE's headless back end answers them (`figure_loop_textures_ack`, B's `atlas_textures_ack`),
!< except after frame 4 (a texture made and replaced before any answer, freed without one), and the lists compared
!< again. The test asks that the lists held textures in every status (to create, to update, to destroy, OK,
!< destroyed) and some update rectangles.
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_f_pointer, c_float, c_int, c_int8_t, &
                                        c_int16_t, c_int64_t, c_long_long, c_null_char, c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, output_unit
use figure_cimgui, only : im_vec2, igBegin, igCreateContext, igDestroyContext, igEnd, igGetFontSize, igGetIO_Nil, &
                          igNewFrame, igPopFont, igPushFont, igRender, igSeparator, igSetCurrentContext,         &
                          igSetNextWindowPos, igSetNextWindowSize, igTextUnformatted
use figure_cimgui_core, only : figure_ImDrawData_texture, figure_ImDrawData_textures, figure_ImTextureData_rect, &
                               figure_ImTextureData_state, figure_loop_textures_ack
use figure_cimgui_enums, only : ImGuiBackendFlags_RendererHasTextures, ImGuiBackendFlags_RendererHasVtxOffset, &
                                ImGuiWindowFlags_NoDecoration, ImGuiWindowFlags_NoDocking
use figure_render, only : render_frame
use figure_render_cpu, only : cpu_renderer
use figure_render_imgui, only : render_frame_from_imgui
use figure_ui_atlas, only : font_config, atlas_init, atlas_add_font_default_bitmap, atlas_texture_data, &
                            atlas_textures_ack, ATLAS_MAX_TEXTURES
use figure_ui_context, only : ui_context
use figure_ui_render, only : ui_render, ui_set_font, ui_render_text
use figure_ui_widgets, only : ui_text, ui_separator
use figure_ui_window, only : ui_new_frame, ui_end_frame, ui_begin, ui_end, ui_set_next_window_pos, &
                             ui_set_next_window_size

implicit none

type, bind(C) :: dear_io
   !< `ImGuiIO`'s first members (imgui.h, 1.93).
   integer(c_int) :: config_flags, backend_flags                  !< ConfigFlags, BackendFlags.
   real(c_float)  :: display_size(2), fb_scale(2)                 !< DisplaySize, DisplayFramebufferScale.
   real(c_float)  :: delta_time, ini_saving_rate                  !< DeltaTime, IniSavingRate.
   type(c_ptr)    :: ini_filename, log_filename, user_data, fonts !< IniFilename, LogFilename, UserData, Fonts.
endtype dear_io

type, bind(C) :: dear_config
   !< `ImFontConfig`.
   character(kind=c_char) :: name(40)                       !< Name.
   type(c_ptr)            :: font_data                      !< FontData.
   integer(c_int)         :: font_data_size                 !< FontDataSize.
   logical(c_bool)        :: owned, merge_mode, pixel_snap_h !< FontDataOwnedByAtlas, MergeMode, PixelSnapH.
   integer(c_int8_t)      :: oversample_h, oversample_v     !< OversampleH, OversampleV.
   integer(c_int16_t)     :: ellipsis_char                  !< EllipsisChar.
   real(c_float)          :: size_pixels                    !< SizePixels.
   type(c_ptr)            :: glyph_ranges, exclude_ranges   !< GlyphRanges, GlyphExcludeRanges.
   real(c_float)          :: glyph_offset(2)                !< GlyphOffset.
   real(c_float)          :: min_adv, max_adv, extra_adv    !< GlyphMin/Max/ExtraAdvanceX.
   integer(c_int)         :: font_no, loader_flags          !< FontNo, FontLoaderFlags.
   real(c_float)          :: multiply, density, extra_scale !< RasterizerMultiply, RasterizerDensity, ExtraSizeScale.
   integer(c_int)         :: flags                          !< Flags.
   type(c_ptr)            :: dst_font, loader, loader_data  !< DstFont, FontLoader, FontLoaderData.
endtype dear_config

type, bind(C) :: dear_texture
   !< `ImTextureData`'s first members.
   integer(c_int)     :: unique_id, status          !< UniqueID, Status.
   type(c_ptr)        :: backend_data, queue_data   !< BackendUserData, QueueUserData.
   integer(c_int64_t) :: tex_id                     !< TexID.
   integer(c_int)     :: format, width, height, bpp !< Format, Width, Height, BytesPerPixel.
   type(c_ptr)        :: pixels                     !< Pixels.
endtype dear_texture

interface
   subroutine igRenderText(pos, text, text_end, hide_text_after_hash) bind(C, name='igRenderText')
   !< `ImGui::RenderText` (imgui_internal.h).
   import :: c_bool, c_char, c_ptr, im_vec2
   implicit none
   type(im_vec2), value   :: pos                  !< Position.
   character(kind=c_char) :: text(*)              !< Text, NUL-terminated.
   type(c_ptr), value     :: text_end             !< Its end, or null.
   logical(c_bool), value :: hide_text_after_hash !< Cut at `##`.
   endsubroutine igRenderText

   function ImFontAtlas_AddFontDefaultBitmap(self, cfg) result(res) bind(C, name='ImFontAtlas_AddFontDefaultBitmap')
   !< `ImFontAtlas::AddFontDefaultBitmap`.
   import :: c_ptr
   implicit none
   type(c_ptr), value :: self !< Atlas.
   type(c_ptr), value :: cfg  !< `const ImFontConfig*` template, or null.
   type(c_ptr)        :: res  !< `ImFont*`.
   endfunction ImFontAtlas_AddFontDefaultBitmap

   function ImFontConfig_ImFontConfig() result(res) bind(C, name='ImFontConfig_ImFontConfig')
   !< `new ImFontConfig()`.
   import :: c_ptr
   implicit none
   type(c_ptr) :: res !< Configuration.
   endfunction ImFontConfig_ImFontConfig

   subroutine ImFontConfig_destroy(self) bind(C, name='ImFontConfig_destroy')
   !< `delete cfg`.
   import :: c_ptr
   implicit none
   type(c_ptr), value :: self !< Configuration.
   endsubroutine ImFontConfig_destroy
endinterface

integer(int32), parameter :: W = 1024_int32          !< Display width [pixels].
integer(int32), parameter :: H = 1024_int32          !< Display height [pixels].
integer(int32), parameter :: NF = 7_int32            !< Frames.
integer(int32), parameter :: PIX_THRESHOLD = 2_int32 !< A pixel differs when a channel differs by more.
integer(int32), parameter :: MAXTEX = 64_int32       !< Textures compared in a frame at most.
real(c_float),  parameter :: BASE = 13.0_c_float     !< The base font size [pixels].
real(c_float),  parameter :: DT = 1.0_c_float / 60.0_c_float !< Frame time [s].
real(c_float),  parameter :: TEXT_SIZES(5) = [18.0_c_float, 24.0_c_float, 30.0_c_float, 38.0_c_float, &
                                              46.0_c_float] !< Sizes of the measured texts.
real(c_float),  parameter :: DRAW_SIZES(4) = [55.0_c_float, 64.0_c_float, 72.0_c_float, 84.0_c_float] !< Sizes of the
                                                                                                        !< drawn texts.
type(ui_context), target  :: ctx                     !< B's context.
type(render_frame)        :: bframe                  !< B's frame.
type(render_frame)        :: dframe                  !< Dear ImGui's frame.
type(cpu_renderer)        :: cpu                     !< The CPU renderer.
type(c_ptr)               :: dctx                    !< Dear ImGui's context.
type(dear_io), pointer    :: io                      !< Its IO.
character(len=:), allocatable :: glyphs              !< The text drawn at each size: 95 characters on 3 lines.
integer(int32)            :: bf                      !< B's font.
integer(int32)            :: nfail = 0_int32         !< Failures.
integer(int32)            :: nprint = 0_int32        !< Failures printed.
integer(int32)            :: grow_measured = 0_int32 !< Texture replacements while texts were measured (B).
integer(int32)            :: grow_drawn = 0_int32    !< ... while texts were drawn (B).
integer(int32)            :: frames_two_tex = 0_int32 !< Frames drawing from two textures or more.
integer(int64)            :: ncmd = 0_int64          !< Commands compared.
integer(int64)            :: nvtx = 0_int64          !< Vertices compared.
integer(int64)            :: nidx = 0_int64          !< Indices compared.
integer(int64)            :: ntexbytes = 0_int64     !< Texture bytes compared.
integer(int64)            :: npix_bad = 0_int64      !< Pixels over the threshold.
integer(int64)            :: npix_diff = 0_int64     !< Pixels differing at all.
integer(int32)            :: nstatus(0:4) = 0_int32  !< Textures seen in each status (ImTextureStatus), both sides equal.
integer(int64)            :: nrects = 0_int64        !< Update rectangles compared.
integer(int32)            :: f                       !< Frame.
logical                   :: ok                      !< Passed.

call setup()
do f = 1_int32, NF
   call igNewFrame()
   call ui_new_frame(ctx, DT)
   if (f == 1_int32 .and. igGetFontSize() /= ctx%font_size) call fail('the base font sizes differ')
   call scene(f)
   call igRender()
   call ui_end_frame(ctx)
   call ui_render(ctx, bframe)
   call render_frame_from_imgui(dframe)
   call compare(f)
   call compare_protocol(f)
   if (f /= 4_int32) then ! the requests answered as the headless back end answers them
      call figure_loop_textures_ack()
      call atlas_textures_ack(ctx%atlas)
      call compare_protocol(f) ! the answers: OK, destroyed
   endif
enddo
call igDestroyContext(dctx)
write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_atlas_grow: frames ', NF, ', commands ', ncmd, &
   ', vertices ', nvtx, ', indices ', nidx, ', texture bytes ', ntexbytes
write(output_unit, '(A,I0,A,I0,A,I0)') 'figure_test_ui_atlas_grow: textures replaced while measuring ', &
   grow_measured, ', while drawing ', grow_drawn, '; frames drawing from two textures or more ', frames_two_tex
write(output_unit, '(A,I0,A,I0,A,I0)') 'figure_test_ui_atlas_grow: pixels differing ', npix_diff, ', over ', &
   PIX_THRESHOLD, ': ', npix_bad
write(output_unit, '(A,5(1X,I0),A,I0)') 'figure_test_ui_atlas_grow: textures seen by status (OK, Destroyed, ' // &
   'WantCreate, WantUpdates, WantDestroy)', nstatus, '; update rectangles compared ', nrects
ok = nfail == 0_int32 .and. npix_bad == 0_int64 .and. grow_measured > 0_int32 .and. grow_drawn > 0_int32 .and. &
     frames_two_tex > 1_int32 .and. all(nstatus > 0_int32) .and. nrects > 0_int64
write(output_unit, '(A,I0)') 'figure_test_ui_atlas_grow: failures ', nfail
write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
if (.not. ok) error stop 1

contains
   subroutine setup()
   !< Dear ImGui's context (no settings file, the renderer's flags, ProggyClean with figure_native.cpp's template) and
   !< B's (the same font from its own copy, the same display); the text of every size.
   type(c_ptr)                :: cfgp, font !< Dear ImGui's template, font.
   type(dear_config), pointer :: dc         !< The template.
   type(font_config)          :: tpl        !< B's template.
   integer(int32)             :: k          !< Counter.
   character(len=97)          :: buf        !< The text, built.

   buf = ''
   do k = 0_int32, 94_int32
      buf(k + 1_int32 + k / 32_int32:k + 1_int32 + k / 32_int32) = achar(32_int32 + k)
      if (mod(k, 32_int32) == 31_int32) buf(k + 2_int32 + k / 32_int32:k + 2_int32 + k / 32_int32) = achar(10)
   enddo
   glyphs = buf(1:97)
   dctx = igCreateContext(c_null_ptr)
   call igSetCurrentContext(dctx)
   call c_f_pointer(igGetIO_Nil(), io)
   io%ini_filename = c_null_ptr
   io%display_size = [real(W, c_float), real(H, c_float)]
   io%delta_time = DT
   io%backend_flags = ior(io%backend_flags, ior(ImGuiBackendFlags_RendererHasTextures, &
                                               ImGuiBackendFlags_RendererHasVtxOffset))
   cfgp = ImFontConfig_ImFontConfig()
   call c_f_pointer(cfgp, dc)
   dc%max_adv = 1.0e30_c_float ! figure_native.cpp's: FLT_MAX overflows at sizes above the reference
   dc%size_pixels = BASE
   font = ImFontAtlas_AddFontDefaultBitmap(io%fonts, cfgp)
   call ImFontConfig_destroy(cfgp)
   if (.not. c_associated(font)) error stop 'figure_test_ui_atlas_grow: Dear ImGui did not add ProggyClean'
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
   !< Frame f's UI, built on both sides in step.
   integer(int32), intent(in) :: f    !< Frame.
   logical(c_bool)            :: vd   !< Dear ImGui's window shown.
   logical                    :: vb   !< B's window shown.
   integer(int32)             :: k    !< Counter.
   integer(int32)             :: fl   !< Window flags.

   fl = ior(ImGuiWindowFlags_NoDecoration, ImGuiWindowFlags_NoDocking)
   call igSetNextWindowPos(im_vec2(0.0_c_float, 0.0_c_float), 0_c_int, im_vec2(0.0_c_float, 0.0_c_float))
   call igSetNextWindowSize(im_vec2(real(W, c_float), real(H, c_float)), 0_c_int)
   vd = igBegin('grow' // c_null_char, c_null_ptr, int(fl, c_int))
   call ui_set_next_window_pos(ctx, 0.0_c_float, 0.0_c_float)
   call ui_set_next_window_size(ctx, real(W, c_float), real(H, c_float))
   vb = ui_begin(ctx, 'grow', fl)
   call both_text('Frame ' // achar(48 + f) // ': the base size, drawn before the atlas grows')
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
      call igSeparator()
      call ui_separator(ctx)
   enddo
   call both_text('The base size again, after the growth')
   call igEnd()
   call ui_end(ctx)
   if (vd .neqv. vb) call fail('the window shown on one side only')
   endsubroutine scene

   subroutine both_text(text)
   !< `TextUnformatted` on both sides.
   character(len=*), intent(in) :: text !< Text.

   call igTextUnformatted(text // c_null_char, c_null_ptr)
   call ui_text(ctx, text)
   endsubroutine both_text

   subroutine push_size(size)
   !< `PushFont(NULL, size)` (B: `SetCurrentFont` at the size).
   real(c_float), intent(in) :: size !< Size [pixels].

   call igPushFont(c_null_ptr, size)
   call ui_set_font(ctx, bf, size)
   endsubroutine push_size

   subroutine pop_size()
   !< `PopFont()` (B: `SetCurrentFont` at the base size).

   call igPopFont()
   call ui_set_font(ctx, bf, BASE)
   endsubroutine pop_size

   subroutine measured(k0, k1)
   !< Texts at sizes TEXT_SIZES(k0:k1), each followed by a separator: their glyphs loaded when they are measured.
   integer(int32), intent(in) :: k0, k1 !< Sizes.
   integer(int32)             :: k      !< Counter.
   integer(int64)             :: v      !< B's texture version before.

   do k = k0, k1
      call push_size(TEXT_SIZES(k))
      v = ctx%atlas%tex_version
      call both_text(glyphs)
      if (ctx%atlas%tex_version /= v) grow_measured = grow_measured + 1_int32
      call igSeparator()
      call ui_separator(ctx)
      call pop_size()
   enddo
   endsubroutine measured

   subroutine drawn(k0, k1, y0, step)
   !< Texts at sizes DRAW_SIZES(k0:k1) drawn by `RenderText` from y0 down, `step` sizes apart (no measuring: their
   !< glyphs loaded while they are drawn).
   integer(int32), intent(in) :: k0, k1 !< Sizes.
   real(c_float),  intent(in) :: y0     !< First text's top [pixels].
   real(c_float),  intent(in) :: step   !< Sizes from a text's top to the next one's.
   integer(int32)             :: k      !< Counter.
   integer(int64)             :: v      !< B's texture version before.
   real(c_float)              :: y      !< A text's top.

   y = y0
   do k = k0, k1
      call push_size(DRAW_SIZES(k))
      v = ctx%atlas%tex_version
      call igRenderText(im_vec2(8.5_c_float, y), glyphs // c_null_char, c_null_ptr, .false._c_bool)
      call ui_render_text(ctx, 8.5_c_float, y, glyphs, .false.)
      if (ctx%atlas%tex_version /= v) grow_drawn = grow_drawn + 1_int32
      call pop_size()
      y = y + step * DRAW_SIZES(k)
   enddo
   endsubroutine drawn

   subroutine fail(msg)
   !< A failure reported (the first 40 printed).
   character(len=*), intent(in) :: msg !< What failed.

   nfail = nfail + 1_int32
   nprint = nprint + 1_int32
   if (nprint <= 40_int32) write(output_unit, '(A)') 'FAIL: ' // msg
   endsubroutine fail

   function itoa(i) result(s)
   !< An integer as text.
   integer(int32), intent(in)    :: i   !< Value.
   character(len=:), allocatable :: s   !< Text.
   character(len=16)             :: buf !< Buffer.

   write(buf, '(I0)') i
   s = trim(buf)
   endfunction itoa

   function dear_uid(p) result(id)
   !< A Dear ImGui texture's `UniqueID` (0 for none).
   type(c_ptr), intent(in)     :: p  !< `ImTextureData*`.
   integer(int32)              :: id !< Its id.
   type(dear_texture), pointer :: t  !< The texture.

   id = 0_int32
   if (.not. c_associated(p)) return
   call c_f_pointer(p, t)
   id = int(t%unique_id, int32)
   endfunction dear_uid

   function b_uid(p) result(id)
   !< A B texture's `unique_id` (0 for none).
   type(c_ptr), intent(in)           :: p  !< Its record's address.
   integer(int32)                    :: id !< Its id.
   type(atlas_texture_data), pointer :: t  !< The texture.

   id = 0_int32
   if (.not. c_associated(p)) return
   call c_f_pointer(p, t)
   id = t%unique_id
   endfunction b_uid

   subroutine compare(f)
   !< Frame f's draw data, the textures it samples and its pictures, Dear ImGui's against B's.
   integer(int32), intent(in) :: f      !< Frame.
   integer(int32)             :: l, c, k, n, ntex, t, ida, idb !< Counters, textures, ids.
   type(c_ptr)                :: tda(MAXTEX), tdb(MAXTEX) !< The textures sampled.
   character(len=:), allocatable :: who !< Where.
   logical                    :: seen   !< Texture already listed.

   if (dframe%nlists /= bframe%nlists) then
      call fail('frame ' // itoa(f) // ': lists ' // itoa(dframe%nlists) // ' and ' // itoa(bframe%nlists))
      return
   endif
   ntex = 0_int32
   do l = 1_int32, dframe%nlists
      associate(a => dframe%lists(l), b => bframe%lists(l))
      who = 'frame ' // itoa(f) // ' list ' // itoa(l)
      if (a%ncmd /= b%ncmd) then
         call fail(who // ': commands ' // itoa(a%ncmd) // ' and ' // itoa(b%ncmd))
         cycle
      endif
      do c = 1_int32, a%ncmd
         ncmd = ncmd + 1_int64
         if (any(transfer(a%clip(:, c), 0_int32, 4) /= transfer(b%clip(:, c), 0_int32, 4))) &
            call fail(who // ' command ' // itoa(c) // ': clip rectangle')
         ida = dear_uid(a%tex_data(c))
         idb = b_uid(b%tex_data(c))
         if (ida /= idb .or. ida == 0_int32 .or. a%tex_id(c) /= 0_c_long_long .or. b%tex_id(c) /= 0_c_long_long) &
            call fail(who // ' command ' // itoa(c) // ': textures ' // itoa(ida) // ' and ' // itoa(idb))
         if (a%vtx_offset(c) /= b%vtx_offset(c) .or. a%idx_offset(c) /= b%idx_offset(c) .or. a%count(c) /= b%count(c)) &
            call fail(who // ' command ' // itoa(c) // ': offsets or count ' // itoa(a%idx_offset(c)) // '+' // &
                      itoa(a%count(c)) // ' and ' // itoa(b%idx_offset(c)) // '+' // itoa(b%count(c)))
         seen = .false.
         do t = 1_int32, ntex
            if (c_associated(tda(t), a%tex_data(c))) seen = .true.
         enddo
         if (.not. seen .and. ntex < MAXTEX .and. ida == idb .and. ida /= 0_int32) then
            ntex = ntex + 1_int32
            tda(ntex) = a%tex_data(c)
            tdb(ntex) = b%tex_data(c)
         endif
      enddo
      n = 0_int32
      if (associated(a%idx)) n = size(a%idx, kind=int32)
      k = 0_int32
      if (associated(b%idx)) k = size(b%idx, kind=int32)
      if (n /= k) then
         call fail(who // ': indices ' // itoa(n) // ' and ' // itoa(k))
      elseif (n > 0_int32) then
         nidx = nidx + int(n, int64)
         if (any(a%idx /= b%idx)) call fail(who // ': indices differ')
      endif
      n = 0_int32
      if (associated(a%vtx)) n = size(a%vtx, kind=int32)
      k = 0_int32
      if (associated(b%vtx)) k = size(b%vtx, kind=int32)
      if (n /= k) then
         call fail(who // ': vertices ' // itoa(n) // ' and ' // itoa(k))
      else
         do k = 1_int32, n
            nvtx = nvtx + 1_int64
            if (transfer(a%vtx(k)%x, 0_int32) /= transfer(b%vtx(k)%x, 0_int32) .or. &
                transfer(a%vtx(k)%y, 0_int32) /= transfer(b%vtx(k)%y, 0_int32) .or. &
                transfer(a%vtx(k)%u, 0_int32) /= transfer(b%vtx(k)%u, 0_int32) .or. &
                transfer(a%vtx(k)%v, 0_int32) /= transfer(b%vtx(k)%v, 0_int32) .or. a%vtx(k)%col /= b%vtx(k)%col) then
               call fail(who // ': vertex ' // itoa(k) // ' differs')
               exit
            endif
         enddo
      endif
      endassociate
   enddo
   if (ntex > 1_int32) frames_two_tex = frames_two_tex + 1_int32
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_atlas_grow: frame ', f, ', lists ', &
      bframe%nlists, ', textures sampled ', ntex, ', B''s texture ', ctx%atlas%tex_w, ' x ', ctx%atlas%tex_h
   do t = 1_int32, ntex
      call compare_texture(f, tda(t), tdb(t))
   enddo
   call compare_pictures(f)
   endsubroutine compare

   subroutine compare_protocol(f)
   !< After frame f's Render: Dear ImGui's textures (`PlatformIO.Textures`) against B's atlas textures by creation, their
   !< ids, statuses, sizes, renderer ids, frames unused and update rectangles.
   integer(int32), intent(in)        :: f       !< Frame.
   integer(int32)                    :: na, nb, k, j, r, slot !< Counts, counters, rank, B's slot.
   integer(c_int)                    :: st, fmt, tw, th, unused, refs, nup !< Dear ImGui's texture's state.
   integer(c_long_long)              :: tid     !< Its renderer id.
   integer(c_int)                    :: rect(4) !< An update rectangle.
   type(c_ptr)                       :: pa      !< Dear ImGui's texture.
   type(atlas_texture_data), pointer :: tb      !< B's.
   character(len=:), allocatable     :: who     !< Where.

   na = int(figure_ImDrawData_textures(c_null_ptr), int32)
   nb = count(ctx%atlas%tex(:)%unique_id > 0_int32)
   if (na /= nb) then
      call fail('frame ' // itoa(f) // ': textures held ' // itoa(na) // ' and ' // itoa(nb))
      return
   endif
   do k = 1_int32, na
      pa = figure_ImDrawData_texture(c_null_ptr, int(k - 1_int32, c_int))
      slot = 0_int32
      do j = 1_int32, ATLAS_MAX_TEXTURES ! B's k-th texture by creation
         if (ctx%atlas%tex(j)%unique_id <= 0_int32) cycle
         r = count(ctx%atlas%tex(:)%unique_id > 0_int32 .and. ctx%atlas%tex(:)%unique_id <= ctx%atlas%tex(j)%unique_id)
         if (r == k) slot = j
      enddo
      tb => ctx%atlas%tex(slot)
      who = 'frame ' // itoa(f) // ' texture ' // itoa(tb%unique_id)
      nup = figure_ImTextureData_state(pa, st, fmt, tw, th, tid, unused, refs)
      if (dear_uid(pa) /= tb%unique_id) call fail(who // ': unique ids ' // itoa(dear_uid(pa)))
      if (int(st, int32) /= tb%status) call fail(who // ': status ' // itoa(int(st, int32)) // ' and ' // itoa(tb%status))
      if (int(tw, int32) /= tb%width .or. int(th, int32) /= tb%height) call fail(who // ': sizes')
      if (int(tid, int64) /= tb%tex_id) call fail(who // ': renderer ids')
      if (int(unused, int32) /= tb%unused_frames) call fail(who // ': frames unused ' // itoa(int(unused, int32)) // &
                                                           ' and ' // itoa(tb%unused_frames))
      if (refs /= 1_c_int) call fail(who // ': references ' // itoa(int(refs, int32)))
      if (st >= 0_c_int .and. st <= 4_c_int .and. int(st, int32) == tb%status) nstatus(st) = nstatus(st) + 1_int32
      if (int(nup, int32) /= tb%n_updates) then
         call fail(who // ': update rectangles ' // itoa(int(nup, int32)) // ' and ' // itoa(tb%n_updates))
         cycle
      endif
      do j = 1_int32, int(nup, int32)
         call figure_ImTextureData_rect(pa, int(j - 1_int32, c_int), rect)
         nrects = nrects + 1_int64
         if (any(int(rect, int32) /= tb%updates(:, j))) call fail(who // ': update rectangle ' // itoa(j))
      enddo
      write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_atlas_grow: frame ', f, ' texture ', &
         tb%unique_id, ': status ', tb%status, ', frames unused ', tb%unused_frames, ', update rectangles ', tb%n_updates
   enddo
   endsubroutine compare_protocol

   subroutine compare_texture(f, pa, pb)
   !< A texture sampled by frame f: Dear ImGui's and B's, size and bytes.
   integer(int32), intent(in)        :: f      !< Frame.
   type(c_ptr),    intent(in)        :: pa, pb !< Dear ImGui's, B's.
   type(dear_texture), pointer       :: ta     !< Dear ImGui's.
   type(atlas_texture_data), pointer :: tb     !< B's.
   integer(c_int8_t), pointer        :: px(:)  !< Dear ImGui's pixels.

   call c_f_pointer(pa, ta)
   call c_f_pointer(pb, tb)
   if (ta%width /= tb%width .or. ta%height /= tb%height .or. ta%bpp /= tb%bpp .or. .not. allocated(tb%pixels)) then
      call fail('frame ' // itoa(f) // ' texture ' // itoa(tb%unique_id) // ': sizes')
      return
   endif
   call c_f_pointer(ta%pixels, px, [ta%width * ta%height * ta%bpp])
   ntexbytes = ntexbytes + int(size(px), int64)
   if (any(px /= tb%pixels)) call fail('frame ' // itoa(f) // ' texture ' // itoa(tb%unique_id) // ': bytes')
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_atlas_grow: frame ', f, ' samples texture ', &
      tb%unique_id, ', ', tb%width, ' x ', tb%height
   endsubroutine compare_texture

   subroutine compare_pictures(f)
   !< Frame f drawn by figure_render_cpu on both sides: no pixel's channel may differ by more than the threshold.
   integer(int32), intent(in) :: f       !< Frame.
   integer(int8), allocatable :: rd(:), rb(:) !< Pictures.
   integer(int32)             :: k, d, m, nbad !< Counter, difference, largest, pixels over.
   real(c_float)              :: clear(3) !< Clear colour.

   clear = [0.1_c_float, 0.2_c_float, 0.3_c_float]
   allocate(rd(3 * W * H), rb(3 * W * H))
   call cpu%render(dframe, W, H, clear, rd)
   call cpu%render(bframe, W, H, clear, rb)
   nbad = 0_int32
   do k = 1_int32, W * H
      m = 0_int32
      d = abs(iand(int(rd(3 * k - 2), int32), 255_int32) - iand(int(rb(3 * k - 2), int32), 255_int32))
      m = max(m, d)
      d = abs(iand(int(rd(3 * k - 1), int32), 255_int32) - iand(int(rb(3 * k - 1), int32), 255_int32))
      m = max(m, d)
      d = abs(iand(int(rd(3 * k), int32), 255_int32) - iand(int(rb(3 * k), int32), 255_int32))
      m = max(m, d)
      if (m > 0_int32) npix_diff = npix_diff + 1_int64
      if (m > PIX_THRESHOLD) nbad = nbad + 1_int32
   enddo
   npix_bad = npix_bad + int(nbad, int64)
   if (nbad > 0_int32) call fail('frame ' // itoa(f) // ': pixels over the threshold ' // itoa(nbad))
   endsubroutine compare_pictures
endprogram figure_test_ui_atlas_grow
