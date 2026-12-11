!< figure_test_font_bytes, the bundled fonts' bytes the Fortran path binds side by side with those the hub hands Dear ImGui.
program figure_test_font_bytes
!< figure_test_font_bytes, the bundled fonts' bytes the Fortran path binds side by side with those the hub hands Dear ImGui.
!<
!< szaghi/figure#15 G3, H3 (H0 a): the fonts of third_party/fonts live in one generated C data file
!< (figure_font_data.c), which the hub (native/figure_native.cpp) reads and src/lib/figure_font_bytes.F90 binds.
!< Checked:
!<
!< 1. each of the seven fonts (`font_bytes`) equals its file of third_party/fonts, to the byte and in size;
!<    `font_index` finds each by its name, refuses another; a number out of range gives no bytes;
!< 2. a headless app with Plex Sans, Plex Mono and a Markdown text (its regular, bold, italic, bold italic and code
!<    faces): every source of Dear ImGui's atlas that is a bundled font is read from its `ImFontConfig`
!<    (`FontData`, `FontDataSize`, as figure_test_ui_font does). The sources the hub adds from the static bytes (Plex
!<    Sans, Plex Mono, each font's Lucide and Noto Sans Math) point at the very bytes Fortran sees (the same address and
!<    size: one copy); those figure_markdown.cpp copies into the atlas equal them to the byte. Every bundled font is
!<    met at least once.
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_f_pointer, c_float, c_int, c_int8_t, &
                                        c_loc, c_ptr
use, intrinsic :: iso_fortran_env, only : int32, int64, output_unit, real64
use figure, only : app_object, ig_begin, ig_end, ig_markdown, ig_set_next_window, ImGuiWindowFlags_NoDecoration
use figure_cimgui, only : igGetFont
use figure_font_bytes, only : FONT_COUNT, FONT_KEYS, FONT_PLEX_SANS, FONT_PLEX_SANS_BOLD, FONT_PLEX_SANS_ITALIC, &
                              FONT_PLEX_SANS_BOLD_ITALIC, FONT_PLEX_MONO, FONT_LUCIDE, FONT_NOTO_MATH, font_bytes, &
                              font_index

implicit none

type, bind(C) :: im_vector
   !< `ImVector`: size, capacity, data.
   integer(c_int) :: size = 0_c_int     !< Size.
   integer(c_int) :: capacity = 0_c_int !< Capacity.
   type(c_ptr)    :: data               !< Data.
endtype im_vector

type, bind(C) :: dear_atlas
   !< `ImFontAtlas`'s first members (imgui.h, 1.93).
   integer(c_int)  :: flags, tex_desired_format, tex_glyph_padding !< Flags, format, padding.
   integer(c_int)  :: tex_min_w, tex_min_h, tex_max_w, tex_max_h  !< Texture limits.
   type(c_ptr)     :: user_data                                   !< UserData.
   type(c_ptr)     :: texref_data                                 !< TexRef._TexData.
   integer(int64)  :: texref_id                                   !< TexRef._TexID.
   type(c_ptr)     :: tex_data                                    !< TexData.
   type(im_vector) :: tex_list                                    !< TexList.
   logical(c_bool) :: locked, has_textures, built, use_colors     !< Locked, RendererHasTextures, ...
   real(c_float)   :: uv_scale(2)                                 !< TexUvScale.
   real(c_float)   :: uv_white(2)                                 !< TexUvWhitePixel.
   type(im_vector) :: fonts                                       !< Fonts.
   type(im_vector) :: sources                                     !< Sources.
endtype dear_atlas

type, bind(C) :: dear_font
   !< `ImFont`'s first members.
   type(c_ptr)     :: last_baked, owner_atlas !< LastBaked, OwnerAtlas.
   integer(c_int)  :: flags                   !< Flags.
   real(c_float)   :: density                 !< CurrentRasterizerDensity.
   integer(c_int)  :: font_id                 !< FontId.
   real(c_float)   :: legacy_size             !< LegacySize.
   type(im_vector) :: sources                 !< Sources.
endtype dear_font

type, bind(C) :: dear_config
   !< `ImFontConfig`'s first members.
   character(kind=c_char) :: name(40)       !< Name.
   type(c_ptr)            :: font_data      !< FontData.
   integer(c_int)         :: font_data_size !< FontDataSize.
endtype dear_config

integer(int32), parameter :: W = 640_int32 !< Display width [pixels].
integer(int32), parameter :: H = 480_int32 !< Display height [pixels].
character(len=*), parameter :: FILES(FONT_COUNT) = [character(len=26) :: 'IBMPlexSans-Regular.ttf', &
   'IBMPlexSans-Bold.ttf', 'IBMPlexSans-Italic.ttf', 'IBMPlexSans-BoldItalic.ttf', 'IBMPlexMono-Regular.ttf', &
   'lucide.ttf', 'NotoSansMath-Regular.ttf'] !< Each font's file in third_party/fonts.
character(len=*), parameter :: MARKDOWN = '# Fonts'//achar(10)//achar(10)//'Plain, **bold**, *italic*, ***both***, '// &
                                          '`code`.'//achar(10) !< A text using every Markdown face.
type(app_object) :: app            !< Application.
integer(int64)   :: nfail          !< Failures.
integer(int32)   :: met(FONT_COUNT) !< Sources met per font.
integer(int32)   :: same           !< Sources pointing at the bound bytes.
integer(int32)   :: copies         !< Sources holding a copy.
integer(int32)   :: k              !< Counter.
logical          :: shown          !< The window is shown.
logical          :: clicked        !< A link was clicked.
integer(int32)   :: stat           !< Status.

nfail = 0_int64
met = 0_int32
same = 0_int32
copies = 0_int32
! 1: the bytes against the files, the names
do k = 1_int32, FONT_COUNT
   call check_file(k)
   if (font_index(trim(FONT_KEYS(k))) /= k) call fail('font_index of '//trim(FONT_KEYS(k)))
enddo
if (font_index('plex') /= 0_int32 .or. font_index('') /= 0_int32) call fail('font_index of another name')
if (associated(font_bytes(0_int32)) .or. associated(font_bytes(FONT_COUNT + 1_int32))) call fail('a font out of range')
! 2: the atlas the hub built
call app%init_headless(W, H)
call app%set_font('plex-mono')
call app%set_font('plex-sans', 15.0_real64)
if (.not. app%next_frame()) error stop 'figure_test_font_bytes: next_frame returned false headless'
call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
shown = ig_begin('font bytes', flags=ImGuiWindowFlags_NoDecoration)
clicked = ig_markdown(MARKDOWN, stat=stat)
if (stat /= 0_int32) call fail('ig_markdown')
call ig_end()
if (.not. app%next_frame()) error stop 'figure_test_font_bytes: next_frame returned false headless'
call check_atlas()
call app%destroy()
do k = 1_int32, FONT_COUNT
   if (met(k) == 0_int32) call fail('no source of '//trim(FONT_KEYS(k))//' in the atlas')
enddo
write(output_unit, '(A,7(1X,I0),A,I0,A,I0)') 'figure_test_font_bytes: sources per font', met, '; the same bytes ', &
   same, ', copies ', copies
if (nfail > 0_int64) then
   write(output_unit, '(A,I0,A)') 'figure_test_font_bytes: ', nfail, ' failures'
   error stop 1
endif
write(output_unit, '(A)') 'figure_test_font_bytes: passed'

contains
   subroutine fail(msg)
   !< A failure reported (the first 60 printed).
   character(len=*), intent(in) :: msg !< What failed.

   nfail = nfail + 1_int64
   if (nfail <= 60_int64) write(output_unit, '(A)') 'FAIL: '//msg
   endsubroutine fail

   subroutine check_file(font)
   !< A font's bound bytes equal its file of third_party/fonts.
   integer(int32), intent(in)     :: font    !< The font.
   integer(c_int8_t), pointer     :: bytes(:) !< Its bound bytes.
   integer(c_int8_t), allocatable :: file(:) !< The file's bytes.
   integer                        :: u, n, ios !< Unit, size, status.

   bytes => font_bytes(font)
   if (.not. associated(bytes)) then
      call fail('no bytes for '//trim(FONT_KEYS(font)))
      return
   endif
   open(newunit=u, file='third_party/fonts/'//trim(FILES(font)), access='stream', form='unformatted', status='old', &
        action='read', iostat=ios)
   if (ios /= 0) then
      call fail('cannot read '//trim(FILES(font)))
      return
   endif
   inquire(unit=u, size=n)
   allocate(file(n))
   read(u, iostat=ios) file
   close(u)
   if (ios /= 0 .or. n /= size(bytes)) then
      call fail('size of '//trim(FONT_KEYS(font)))
      return
   endif
   if (any(file /= bytes)) call fail('bytes of '//trim(FONT_KEYS(font)))
   write(output_unit, '(A,A,A,I0,A)') 'figure_test_font_bytes: ', trim(FONT_KEYS(font)), ' ', n, ' bytes'
   endsubroutine check_file

   subroutine check_atlas()
   !< Every bundled source of Dear ImGui's atlas: the bound bytes themselves, or a copy equal to the byte.
   type(dear_font),   pointer :: fp        !< A font.
   type(dear_atlas),  pointer :: ap        !< The atlas.
   type(dear_config), pointer :: cp        !< A source.
   type(c_ptr),       pointer :: fl(:), sl(:) !< Fonts, sources.
   integer(c_int8_t), pointer :: bytes(:)  !< The bound bytes.
   integer(c_int8_t), pointer :: dbytes(:) !< Dear ImGui's.
   character(len=40)          :: nm        !< A source's name.
   integer(int32)             :: i, j, font !< Counters, the font.
   logical                    :: shared    !< The source must point at the bound bytes.

   call c_f_pointer(igGetFont(), fp)
   call c_f_pointer(fp%owner_atlas, ap)
   call c_f_pointer(ap%fonts%data, fl, [ap%fonts%size])
   do i = 1_int32, int(ap%fonts%size, int32)
      call c_f_pointer(fl(i), fp)
      call c_f_pointer(fp%sources%data, sl, [fp%sources%size])
      do j = 1_int32, int(fp%sources%size, int32)
         call c_f_pointer(sl(j), cp)
         nm = cname(cp%name)
         shared = .true.
         select case (trim(nm))
         case ('IBM Plex Sans')
            font = FONT_PLEX_SANS
         case ('IBM Plex Mono')
            font = FONT_PLEX_MONO
         case ('Lucide')
            font = FONT_LUCIDE
         case ('Noto Sans Math')
            font = FONT_NOTO_MATH
         case ('IBM Plex Sans (Markdown)')
            font = FONT_PLEX_SANS
            shared = .false.
         case ('IBM Plex Sans Bold')
            font = FONT_PLEX_SANS_BOLD
            shared = .false.
         case ('IBM Plex Sans Italic')
            font = FONT_PLEX_SANS_ITALIC
            shared = .false.
         case ('IBM Plex Sans Bold Italic')
            font = FONT_PLEX_SANS_BOLD_ITALIC
            shared = .false.
         case ('IBM Plex Mono (Markdown)')
            font = FONT_PLEX_MONO
            shared = .false.
         case default
            cycle
         endselect
         met(font) = met(font) + 1_int32
         bytes => font_bytes(font)
         if (int(cp%font_data_size, int32) /= size(bytes, kind=int32)) then
            call fail('size of the source '//trim(nm))
            cycle
         endif
         if (shared) then
            if (.not. c_associated(cp%font_data, c_loc(bytes(1)))) call fail('the source '//trim(nm)//' is a copy')
            same = same + 1_int32
         else
            copies = copies + 1_int32
         endif
         call c_f_pointer(cp%font_data, dbytes, [cp%font_data_size])
         if (any(dbytes /= bytes)) call fail('bytes of the source '//trim(nm))
      enddo
   enddo
   endsubroutine check_atlas

   function cname(name) result(s)
   !< A C name (NUL-terminated array) as a blank-padded string.
   character(kind=c_char), intent(in) :: name(:) !< Name.
   character(len=40)                  :: s       !< String.
   integer(int32)                     :: k       !< Counter.

   s = ''
   do k = 1_int32, min(size(name, kind=int32), 40_int32)
      if (name(k) == achar(0)) exit
      s(k:k) = name(k)
   enddo
   endfunction cname
endprogram figure_test_font_bytes
