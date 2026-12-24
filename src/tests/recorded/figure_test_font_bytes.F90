!< figure_test_font_bytes, the bundled fonts' bytes the Fortran path binds, and the sources its atlas holds of them.
program figure_test_font_bytes
!< figure_test_font_bytes, the bundled fonts' bytes the Fortran path binds, and the sources its atlas holds of them.
!<
!< szaghi/figure#15 G3, H3 (H0 a), P27 (K12): the fonts of third_party/fonts live in one generated C data file
!< (figure_font_data.c), which src/lib/figure_font_bytes.F90 binds. Once a side-by-side test of the bytes the hub handed
!< Dear ImGui; since K12 it checks the Fortran path's atlas, its count of sources per font checked against the one
!< recorded from it where it equalled Dear ImGui's (figure_test_expect, src/tests/data/sbs). Checked:
!<
!< 1. each of the sixteen fonts (`font_bytes`) equals its file of third_party/fonts, to the byte and in size;
!<    `font_index` finds each by its name, refuses another; a number out of range gives no bytes;
!< 2. a headless app with Plex Sans, Plex Mono and a Markdown text (its regular, bold, italic, bold italic and code
!<    faces): every source of the application's atlas (figure_core_state's context) that is a bundled font, found by
!<    its name, holds the bound bytes to the byte (a copy); the sources met per font (`atlas: sources per font`) as
!<    recorded; every bundled font of the interface met at least once;
!< 3. foresight's nine faces (szaghi/figure#17 D4), loaded by name on a later frame: each one source of the atlas, a
!<    copy of the bound bytes.
use, intrinsic :: iso_c_binding, only : c_associated, c_int8_t
use, intrinsic :: iso_fortran_env, only : int32, int64, output_unit, real64
use figure, only : app_object, ig_begin, ig_end, ig_markdown, ig_set_next_window, ImGuiWindowFlags_NoDecoration
use figure_core_state, only : cs_ctx
use figure_font_bytes, only : FONT_COUNT, FONT_KEYS, FONT_PLEX_SANS, FONT_PLEX_SANS_BOLD, FONT_PLEX_SANS_ITALIC, &
                              FONT_PLEX_SANS_BOLD_ITALIC, FONT_PLEX_MONO, FONT_LUCIDE, FONT_NOTO_MATH, font_bytes, &
                              font_index
use figure_test_expect, only : expect, expect_done
use figure_font_registry, only : get_font

implicit none

integer(int32), parameter :: W = 640_int32 !< Display width [pixels].
integer(int32), parameter :: H = 480_int32 !< Display height [pixels].
character(len=*), parameter :: FILES(FONT_COUNT) = [character(len=30) :: 'IBMPlexSans-Regular.ttf', &
   'IBMPlexSans-Bold.ttf', 'IBMPlexSans-Italic.ttf', 'IBMPlexSans-BoldItalic.ttf', 'IBMPlexMono-Regular.ttf', &
   'lucide.ttf', 'NotoSansMath-Regular.ttf', 'LiberationSans-Regular.ttf', 'LiberationSans-Bold.ttf', &
   'LiberationSans-Italic.ttf', 'LiberationSans-BoldItalic.ttf', 'lmroman10-regular.otf', 'lmroman10-bold.otf', &
   'lmroman10-italic.otf', 'lmroman10-bolditalic.otf', 'latinmodern-math.otf'] !< Each font's file in third_party/fonts.
character(len=*), parameter :: MARKDOWN = '# Fonts'//achar(10)//achar(10)//'Plain, **bold**, *italic*, ***both***, '// &
                                          '`code`.'//achar(10) !< A text using every Markdown face.
type(app_object) :: app            !< Application.
integer(int64)   :: nfail          !< Failures.
integer(int32)   :: met(FONT_COUNT) !< Sources met per font.
integer(int32)   :: copies         !< Sources holding a copy.
integer(int32)   :: k              !< Counter.
logical          :: shown          !< The window is shown.
logical          :: clicked        !< A link was clicked.
integer(int32)   :: stat           !< Status.
logical          :: ok_e           !< The recorded checks passed.
character(len=:), allocatable :: err !< A font's failure.

nfail = 0_int64
met = 0_int32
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
do k = 1_int32, FONT_NOTO_MATH
   if (met(k) == 0_int32) call fail('no source of '//trim(FONT_KEYS(k))//' in the atlas')
enddo
call expect('atlas: sources per font', met(1:FONT_NOTO_MATH))
write(output_unit, '(A,7(1X,I0),A,I0)') 'figure_test_font_bytes: sources per font', met(1:FONT_NOTO_MATH), '; copies ', &
                                        copies
! foresight's faces (szaghi/figure#17 D4), loaded by name on a frame: each in the atlas as its own source, a copy
if (.not. app%next_frame()) error stop 'figure_test_font_bytes: next_frame returned false headless'
do k = FONT_NOTO_MATH + 1_int32, FONT_COUNT
   if (.not. c_associated(get_font(trim(FONT_KEYS(k)), err))) call fail('get_font of '//trim(FONT_KEYS(k)))
enddo
if (.not. app%next_frame()) error stop 'figure_test_font_bytes: next_frame returned false headless'
met = 0_int32
call check_atlas()
do k = FONT_NOTO_MATH + 1_int32, FONT_COUNT
   if (met(k) /= 1_int32) call fail('no single source of '//trim(FONT_KEYS(k))//' in the atlas')
enddo
call app%destroy()
call expect_done(ok_e)
if (.not. ok_e) call fail('the recorded checks')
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
   !< Every bundled source of the application's atlas, found by its name: a copy of the bound bytes, equal to the byte.
   integer(c_int8_t), pointer :: bytes(:)  !< The bound bytes.
   character(len=:), allocatable :: nm     !< A source's name.
   integer(int32)             :: f, j, s, font !< Font, counter, source, the bundled font.

   if (.not. allocated(cs_ctx)) error stop 'figure_test_font_bytes: the application has no context'
   associate(at => cs_ctx%atlas)
   do f = 1_int32, at%nfont
      do j = 1_int32, at%font(f)%nsrc
         s = at%font(f)%src(j)
         nm = trim(at%src(s)%cfg%name)
         select case (nm)
         case ('IBM Plex Sans', 'IBM Plex Sans (Markdown)')
            font = FONT_PLEX_SANS
         case ('IBM Plex Mono', 'IBM Plex Mono (Markdown)')
            font = FONT_PLEX_MONO
         case ('Lucide')
            font = FONT_LUCIDE
         case ('Noto Sans Math')
            font = FONT_NOTO_MATH
         case ('IBM Plex Sans Bold')
            font = FONT_PLEX_SANS_BOLD
         case ('IBM Plex Sans Italic')
            font = FONT_PLEX_SANS_ITALIC
         case ('IBM Plex Sans Bold Italic')
            font = FONT_PLEX_SANS_BOLD_ITALIC
         case default
            font = font_index(nm) ! foresight's faces: their sources named as their keys
            if (font <= FONT_NOTO_MATH) cycle
         endselect
         met(font) = met(font) + 1_int32
         copies = copies + 1_int32
         bytes => font_bytes(font)
         if (.not. allocated(at%src(s)%data)) then
            call fail('no bytes in the source '//nm)
            cycle
         endif
         if (size(at%src(s)%data, kind=int32) /= size(bytes, kind=int32)) then
            call fail('size of the source '//nm)
            cycle
         endif
         if (any(at%src(s)%data /= bytes)) call fail('bytes of the source '//nm)
      enddo
   enddo
   endassociate
   endsubroutine check_atlas
endprogram figure_test_font_bytes
