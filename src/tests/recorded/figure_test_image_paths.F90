!< figure_test_image_paths_work, the task's work of figure_test_image_paths (a module procedure: it runs on a task's
!< thread).
module figure_test_image_paths_work
!< figure_test_image_paths_work, the task's work of figure_test_image_paths (a module procedure: it runs on a task's
!< thread).
use, intrinsic :: iso_fortran_env, only : int8, int32
use figure, only : FIG_ERR_ARGUMENT, FIG_OK, fig_read_image, figure_last_error, task_handle_object

implicit none
private
public :: decode_job, decode_work

type :: decode_job
   !< A PNG read `times` times on a task's thread (the public `fig_read_image`), compared with the pixels the main
   !< thread read before (the seam), each read followed by a corrupt file's, its message compared with the one the main
   !< thread got.
   character(len=256)         :: path = ''         !< The PNG.
   character(len=256)         :: bad = ''          !< A corrupt PNG.
   character(len=512)         :: message = ''      !< The message expected for it (the seam's, under fig_read_image).
   integer(int32)             :: times = 0_int32   !< Reads.
   integer(int8), allocatable :: expected(:,:,:)   !< The pixels the PNG holds (the seam's read).
   integer(int32)             :: equal = 0_int32   !< Reads equal to `expected`.
   integer(int32)             :: refused = 0_int32 !< Refusals of the corrupt file with the message expected.
endtype decode_job

contains
   recursive subroutine decode_work(h, data)
   !< The reads of a decode_job.
   type(task_handle_object), intent(inout) :: h           !< Handle.
   class(*),                 intent(inout) :: data        !< A decode_job.
   integer(int8), allocatable              :: rgba(:,:,:) !< Pixels read.
   integer(int32)                          :: k           !< Read.
   integer(int32)                          :: s           !< Status.

   select type (data)
   type is (decode_job)
      do k = 1_int32, data%times
         if (h%cancelled()) return
         call fig_read_image(trim(data%path), rgba, s)
         if (s == FIG_OK) then
            if (all(shape(rgba) == shape(data%expected))) then
               if (all(rgba == data%expected)) data%equal = data%equal + 1_int32
            endif
         endif
         call fig_read_image(trim(data%bad), rgba, s)
         if (s == FIG_ERR_ARGUMENT .and. figure_last_error() == trim(data%message)) &
            data%refused = data%refused + 1_int32
      enddo
   endselect
   endsubroutine decode_work
endmodule figure_test_image_paths_work

program figure_test_image_paths
!< figure_test_image_paths, PNG and JPEG files read and written by the Fortran path, recorded (figure_test_expect).
!<
!< szaghi/figure#15 G3, the image files' seam (src/paths/fortran/image/: SDL3's file reads and writes, stb_image and
!< stb_image_write). Once a side-by-side test against native/figure_image.cpp (to the byte); since P27 (K12) the seam
!< runs alone and its results are compared with those recorded from it where it equalled the C++ (src/tests/data/sbs):
!<
!< - reads (status, width, height, a 64-bit digest of every decoded byte; a refusal's status and message): PNGs written
!<   by the encoder (1 to 4 channels, 1 x 1 to 300 x 200) and JPEGs (1 to 4 channels, qualities 1 to 100, sizes not a
!<   multiple of the blocks); independent files embedded below (palettes of 2 and 4 bits with a transparent entry,
!<   1-bit and 16-bit grey, grey + alpha, 16-bit RGB, Adam7-interlaced RGB and RGBA; progressive, grey, 4:4:4, 4:2:2,
!<   restart markers, CMYK JPEGs); images of the repository (docs/public, src/tests/data: status and size only, their
!<   bytes change with the documentation and the goldens);
!< - read refusals: no name, a missing file, a folder, an empty file, a text file, a BMP, the signatures alone, PNGs
!<   cut at several lengths or with their compressed data damaged, an IHDR too large or of zero width, JPEGs cut or
!<   with a zeroed header, a progressive JPEG cut in its frame header; one cut after it, which stb_image decodes from
!<   memory it never initialised (two reads differ), checked by status and size only;
!< - writes (the files' sizes and digests): PNG and JPEG of 1 to 4 channels, JPEG qualities 1 to 100; refusals: no
!<   name, 0 and 5 channels, sizes <= 0, qualities -1 and 101, a row of 2 GiB, a missing folder, a folder as the file;
!< - a task reading a PNG and a corrupt PNG through the public `fig_read_image` while the main thread reads a corrupt
!<   JPEG through the seam: every read the main thread's pixels, each thread's message its own (stb_image's reason is
!<   per thread).
!<
!< A refusal's message is recorded unless its status is FIG_ERR_FAILED (the system's reason, which differs between
!< platforms). The statuses expected are checked as well. The files are `figure_test_image_paths.*.tmp`, removed at
!< the end. Not covered: a file of 2 GiB or more, and the out-of-memory paths.
use, intrinsic :: iso_c_binding, only : c_associated, c_f_pointer, c_int, c_loc, c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : error_unit, int8, int32, int64, output_unit
use figure, only : FIG_ERR_ARGUMENT, FIG_ERR_FAILED, FIG_OK, figure_last_error, task_object
use figure_hub_error, only : hub_last_error_set
use figure_image_files, only : img_free, img_read, img_write
use figure_test_expect, only : expect, expect_done
use figure_test_image_paths_work, only : decode_job, decode_work

implicit none
character(len=*), parameter :: STEM = 'figure_test_image_paths.' !< Temporary files' prefix.
integer(c_int),   parameter :: ANY_STATUS = -1000_c_int          !< A case whose status is not prescribed.
! The independent files: made by Pillow 10.2 (libpng, libjpeg) and ImageMagick (convert), not by FIGURE's encoder.
character(len=*), parameter :: FX_PAL = & !< 7 x 5, 4-bit palette with a transparent entry (tRNS), PIL.
   '89504E470D0A1A0A0000000D49484452000000070000000504030000007BB4EBEB00000012504C5445D0CE9140D8DA868EB89E48'// &
   'AEAE0EA12B39D7357AD69E0000000374524E53FFFF00D7CA0D410000001F49444154789C63080D363660080D5266601054520012'// &
   '020C0C0CA22E2E01002D770337AE51835B0000000049454E44AE426082'
character(len=*), parameter :: FX_PAL2 = & !< 9 x 6, 2-bit palette, PIL.
   '89504E470D0A1A0A0000000D49484452000000090000000602030000006CA95C560000000C504C54457DCF985F7DB8A3339D2B32'// &
   '99809DE2F90000001F49444154789C63F8B7FA00C3D5D50E0CA10C0C0C0E406CB5FE00C3AFF507006BA808D1950BA0A600000000'// &
   '49454E44AE426082'
character(len=*), parameter :: FX_GREY1 = & !< 9 x 5, 1-bit grey, PIL.
   '89504E470D0A1A0A0000000D4948445200000009000000050100000000BF28FBC60000001749444154789C63606060E063602960'// &
   '626A64606860000007EC0188216B8BB10000000049454E44AE426082'
character(len=*), parameter :: FX_GREY16 = & !< 6 x 4, 16-bit grey, PIL.
   '89504E470D0A1A0A0000000D4948445200000006000000041000000000D8FFCDDC0000002349444154789C63646050D684414603'// &
   '4B1853459305C651D154B684725434952D0D3401B4D407661013995D0000000049454E44AE426082'
character(len=*), parameter :: FX_LA = & !< 8 x 5, 8-bit grey + alpha, PIL.
   '89504E470D0A1A0A0000000D4948445200000008000000050804000000D29865DE0000003C49444154789C633415E496E581C3FD'// &
   'B22C8A9A102644F8812C8B92268CC323CB23FB5013AE82479647965BF3A12C8B9266194485268FEC7E591E5900C6960B8A7049DB'// &
   '510000000049454E44AE426082'
character(len=*), parameter :: FX_ILRGB = & !< 11 x 9, 8-bit RGB, Adam7-interlaced, ImageMagick.
   '89504E470D0A1A0A0000000D494844520000000B0000000908020000011C0171EC000000206348524D00007A26000080840000FA'// &
   '00000080E8000075300000EA6000003A98000017709CBA513C00000006624B474400FF00FF00FFA0BDA7930000008A4944415418'// &
   'D36366D0F8AF61F3822562C5090D8D130C536C3633BC7952CDACF3E7F1AA496A5F641898BD8C6EEED4556436FFCDA473E50904B1'// &
   'E85C79A223F24447E409A3D8A48F5E5CB790118BCE95273A5C50E4C5F54487EB09A3AAEE1B142562599FC4B8108878BE17D72731'// &
   'AE4F8CDCB13F5459DFE2412C62599FC458F121EC2A54F1AB5045E50200B170779375768FFA0000000049454E44AE426082'
character(len=*), parameter :: FX_ILRGBA = & !< 8 x 8, 8-bit RGBA, Adam7-interlaced, ImageMagick.
   '89504E470D0A1A0A0000000D4948445200000008000000080806000001B3088E1D000000206348524D00007A26000080840000FA'// &
   '00000080E8000075300000EA6000003A98000017709CBA513C00000006624B474400FF00FF00FFA0BDA7930000007F4944415418'// &
   'D36360D0F82FC830C566732B83CE9FC75B0F084CD764F632BAE9BD5357711693CE95274B74AE3C59C22836E963B217D72D2B1866'// &
   'D1B9F264890ED7937B50BC845155F78D1E8A0AB1AC4F41625C9FAC60185D200826001764E48EFD61A5CAFA56161786E860FD248B'// &
   '0307615300E7ABB27E42310145A12A94060006255DBDAA99B1CC0000000049454E44AE426082'
character(len=*), parameter :: FX_RGB16 = & !< 11 x 9, 16-bit RGB, ImageMagick.
   '89504E470D0A1A0A0000000D494844520000000B0000000910020000003B969D39000000206348524D00007A26000080840000FA'// &
   '00000080E8000075300000EA6000003A98000017709CBA513C00000006624B4744FFFFFFFFFFFF0958F7DC000000364944415428'// &
   'CF636460D0D0F8FF5F559595F5ED5BF248166E6E53D39F3FB9B95959C925879C11AAAA048C20DF2DF4F2082E2F50CD150057FAD2'// &
   '34BBC0B8E70000000049454E44AE426082'
character(len=*), parameter :: FX_JPROG = & !< 20 x 12, progressive JPEG, quality 80, PIL (libjpeg).
   'FFD8FFE000104A46494600010100000100010000FFDB00430006040506050406060506070706080A100A0A09090A140E0F0C1017'// &
   '141818171416161A1D251F1A1B231C1616202C20232627292A29191F2D302D283025282928FFDB0043010707070A080A130A0A13'// &
   '281A161A282828282828282828282828282828282828282828282828282828282828282828282828282828282828282828282828'// &
   '2828FFC2001108000C001403012200021101031101FFC4001800000301010000000000000000000000000003040205FFC4001601'// &
   '01010100000000000000000000000000040103FFDA000C03010002100310000001C3515692E39E08FF00FFC4001A100003000301'// &
   '000000000000000000000001020304121311FFDA000801010001050250125A5390E930FB787191DEF89235FFC4001E1100020103'// &
   '05000000000000000000000001020003055111618191E2FFDA0008010301013F0170114AE001DF38952E2F4D8A281A0DBD4FFFC4'// &
   '001E110001030403000000000000000000000001000211041213F0214191FFDA0008010201013F01272555CEEA4EF29CF04C93BE'// &
   'AFFFC4001F1000010401050100000000000000000000010002031104132131417252FFDA0008010100063F027562D8E05B90D3C7'// &
   '636FEB7403E3881F25463565AF6985F6E35DA3B70BFFC4001D10010002010501000000000000000000000100113121417181F091'// &
   'FFDA0008010100013F21D4B0D856FA866614D9BF155E636802FDB0E722B97B796502CAADBBACF442874803E4FFDA000C03010002'// &
   '00030000001018CFFFC4001B11000202030100000000000000000000000121114100315171FFDA0008010301013F10D28E896C76'// &
   '168F6AF246D219CA558FFFC4001B11010002020300000000000000000000000111210031416181FFDA0008010201013F108BD279'// &
   '5B28AA52CF98B912F58FFFC4001C1001010003000301000000000000000000011100213141516181FFDA0008010100013F105360'// &
   'AE04D065C66E0BC77E72092136076F0C80DBC732272029AE78F87023A80EA801E7EB038DC6F5295B745F9960601AD10FAF6B9FFF'// &
   'D9'
character(len=*), parameter :: FX_JGREY = & !< 10 x 10, grey JPEG, quality 85, PIL.
   'FFD8FFE000104A46494600010100000100010000FFDB0043000503040404030504040405050506070C08070707070F0B0B090C11'// &
   '0F1212110F111113161C1713141A1511111821181A1D1D1F1F1F13172224221E241C1E1F1EFFC0000B08000A000A01011100FFC4'// &
   '001F0000010501010101010100000000000000000102030405060708090A0BFFC400B5100002010303020403050504040000017D'// &
   '01020300041105122131410613516107227114328191A1082342B1C11552D1F02433627282090A161718191A25262728292A3435'// &
   '363738393A434445464748494A535455565758595A636465666768696A737475767778797A838485868788898A92939495969798'// &
   '999AA2A3A4A5A6A7A8A9AAB2B3B4B5B6B7B8B9BAC2C3C4C5C6C7C8C9CAD2D3D4D5D6D7D8D9DAE1E2E3E4E5E6E7E8E9EAF1F2F3F4'// &
   'F5F6F7F8F9FAFFDA0008010100003F00AF6B0DB586837A61F01B4B1480C10196FC46EE1BE504A88DB070771504F43CF7A58B4EFD'// &
   'D27FC5BFFE11FF002FFF00FDAABCF2F7C53E26FF008476CFFE2A2D5FFE3ED3FE5F64FEE3FBD6CC5E29F137949FF1516AFF00747F'// &
   'CBEC9FE35FFFD9'
character(len=*), parameter :: FX_J444 = & !< 16 x 16, JPEG 4:4:4, quality 90, PIL.
   'FFD8FFE000104A46494600010100000100010000FFDB0043000302020302020303030304030304050805050404050A070706080C'// &
   '0A0C0C0B0A0B0B0D0E12100D0E110E0B0B1016101113141515150C0F171816141812141514FFDB00430103040405040509050509'// &
   '140D0B0D141414141414141414141414141414141414141414141414141414141414141414141414141414141414141414141414'// &
   '1414FFC00011080010001003011100021101031101FFC4001F000001050101010101010000000000000000010203040506070809'// &
   '0A0BFFC400B5100002010303020403050504040000017D01020300041105122131410613516107227114328191A1082342B1C115'// &
   '52D1F02433627282090A161718191A25262728292A3435363738393A434445464748494A535455565758595A636465666768696A'// &
   '737475767778797A838485868788898A92939495969798999AA2A3A4A5A6A7A8A9AAB2B3B4B5B6B7B8B9BAC2C3C4C5C6C7C8C9CA'// &
   'D2D3D4D5D6D7D8D9DAE1E2E3E4E5E6E7E8E9EAF1F2F3F4F5F6F7F8F9FAFFC4001F01000301010101010101010100000000000001'// &
   '02030405060708090A0BFFC400B51100020102040403040705040400010277000102031104052131061241510761711322328108'// &
   '144291A1B1C109233352F0156272D10A162434E125F11718191A262728292A35363738393A434445464748494A53545556575859'// &
   '5A636465666768696A737475767778797A82838485868788898A92939495969798999AA2A3A4A5A6A7A8A9AAB2B3B4B5B6B7B8B9'// &
   'BAC2C3C4C5C6C7C8C9CAD2D3D4D5D6D7D8D9DAE2E3E4E5E6E7E8E9EAF2F3F4F5F6F7F8F9FAFFDA000C03010002110311003F00A5'// &
   'A7D9D9E85E12D59ADFE17B5CDBCCAD696CD71AAAC124AAE76062820601B692C54337DD2324735F7BC6B9B54C462A2A79859AF79D'// &
   'A174ADAEFCEB4BE97696FB743872B82CAF856BD5C4662B9EA43D9F2F2FDAA8B95F2B734E5CA9B95B9536A2F48EAD6AA7873C41FF'// &
   '0008A592E83F0FF48D35A79D6195354925BB691461F747B3C9DBB4A80D90E0F983EE9C67F31F0EE8E0B199E6333DCC71739470D1'// &
   'B53715C91E79A7195E4DC936A0DAE5FEFA9744619B54C0E5DC354F2FC563DCE5889C15A3CB0928C2F36D26E77F79415F649D9DDC'// &
   '93593AD5FE89FF00121D293E2C789BF8AEA6871AA7FBB1B67CBFFAE8300FD7B565C558EC4FFB457797D3EC9FEE7D5F5F4FEAE7BF'// &
   '9F60F19FF09F94C32DA5D6A4A3CB43FC3077BFFD7C564FCDAF84825B2F08F88FC57689AB787FC63A85F410A35C4F7D6D04B2BCAE'// &
   'AA725DAE0B1C46215C1E9B300773FA664384CCF84B83A9D0F694694EAB9549454AA2B393D138B82E59256524925CC9EEEEDF666B'// &
   '3CDABE7F4729C1D7A30A3858A4A2AF18A94ED3938F2D3D534E3BF54ECB5BBFFFD9'
character(len=*), parameter :: FX_J422 = & !< 18 x 10, JPEG 4:2:2, quality 70, PIL.
   'FFD8FFE000104A46494600010100000100010000FFDB0043000A07070807060A0808080B0A0A0B0E18100E0D0D0E1D1516111823'// &
   '1F2524221F2221262B372F26293429212230413134393B3E3E3E252E4449433C48373D3E3BFFDB0043010A0B0B0E0D0E1C10101C'// &
   '3B2822283B3B3B3B3B3B3B3B3B3B3B3B3B3B3B3B3B3B3B3B3B3B3B3B3B3B3B3B3B3B3B3B3B3B3B3B3B3B3B3B3B3B3B3B3B3B3B3B'// &
   '3B3BFFC0001108000A001203012100021101031101FFC4001F000001050101010101010000000000000000010203040506070809'// &
   '0A0BFFC400B5100002010303020403050504040000017D01020300041105122131410613516107227114328191A1082342B1C115'// &
   '52D1F02433627282090A161718191A25262728292A3435363738393A434445464748494A535455565758595A636465666768696A'// &
   '737475767778797A838485868788898A92939495969798999AA2A3A4A5A6A7A8A9AAB2B3B4B5B6B7B8B9BAC2C3C4C5C6C7C8C9CA'// &
   'D2D3D4D5D6D7D8D9DAE1E2E3E4E5E6E7E8E9EAF1F2F3F4F5F6F7F8F9FAFFC4001F01000301010101010101010100000000000001'// &
   '02030405060708090A0BFFC400B51100020102040403040705040400010277000102031104052131061241510761711322328108'// &
   '144291A1B1C109233352F0156272D10A162434E125F11718191A262728292A35363738393A434445464748494A53545556575859'// &
   '5A636465666768696A737475767778797A82838485868788898A92939495969798999AA2A3A4A5A6A7A8A9AAB2B3B4B5B6B7B8B9'// &
   'BAC2C3C4C5C6C7C8C9CAD2D3D4D5D6D7D8D9DAE2E3E4E5E6E7E8E9EAF2F3F4F5F6F7F8F9FAFFDA000C03010002110311003F008E'// &
   '38E2B7B09CA6825D181442F3852C0F19C6D3CE39C64D4C2D6F3EC318B4D1EDE22EC1584CCD2123AE4636E318E7AF5ED5BE2671AB'// &
   '98C3DA547652BE8BF955F7BF7F2327C94E8DA757686B6FEF696DFF004D4D15D3F59D83FE25D63D3FE793FF00F15454BC661EFF00'// &
   '1BFBD7F91AAA385B7C72FBD7F91C3CDABEA7FD9D0FFC4C6EFF00D68FF96EDE87DEAD313742DA6B83E74ACCDB9E4F998F0A3A9AEE'// &
   '8D3853CC2F0493B4B6F43DBAD46952A739538A4ED0D95BED2369608760FDD274FEE8A2BCC7395F73D65276DCFFD9'
character(len=*), parameter :: FX_JRST = & !< 24 x 16, JPEG with restart markers (DRI), quality 75, PIL.
   'FFD8FFE000104A46494600010100000100010000FFDB004300080606070605080707070909080A0C140D0C0B0B0C1912130F141D'// &
   '1A1F1E1D1A1C1C20242E2720222C231C1C2837292C30313434341F27393D38323C2E333432FFDB0043010909090C0B0C180D0D18'// &
   '32211C21323232323232323232323232323232323232323232323232323232323232323232323232323232323232323232323232'// &
   '3232FFC00011080010001803012200021101031101FFC4001F000001050101010101010000000000000000010203040506070809'// &
   '0A0BFFC400B5100002010303020403050504040000017D01020300041105122131410613516107227114328191A1082342B1C115'// &
   '52D1F02433627282090A161718191A25262728292A3435363738393A434445464748494A535455565758595A636465666768696A'// &
   '737475767778797A838485868788898A92939495969798999AA2A3A4A5A6A7A8A9AAB2B3B4B5B6B7B8B9BAC2C3C4C5C6C7C8C9CA'// &
   'D2D3D4D5D6D7D8D9DAE1E2E3E4E5E6E7E8E9EAF1F2F3F4F5F6F7F8F9FAFFC4001F01000301010101010101010100000000000001'// &
   '02030405060708090A0BFFC400B51100020102040403040705040400010277000102031104052131061241510761711322328108'// &
   '144291A1B1C109233352F0156272D10A162434E125F11718191A262728292A35363738393A434445464748494A53545556575859'// &
   '5A636465666768696A737475767778797A82838485868788898A92939495969798999AA2A3A4A5A6A7A8A9AAB2B3B4B5B6B7B8B9'// &
   'BAC2C3C4C5C6C7C8C9CAD2D3D4D5D6D7D8D9DAE2E3E4E5E6E7E8E9EAF2F3F4F5F6F7F8F9FAFFDD00040001FFDA000C0301000211'// &
   '0311003F008A28E2B5D36E0A7874BA3031C65EE423303C038D879C738C9E9D7BD581677DFD9D10B2D0ED612EE1584ECD2161D72B'// &
   '8DB8C639EBF7874AAF732D9FFA25B0F136A3DE465FF48FA039C7FBD4C68F4BBCD46317363AB4B2A282EF2C68CC5881DCBE7EEED1'// &
   'F856DCCF13983AB35A42F2D79B7DA3BB4B7D7E412A5CB074D27A2505A4B572D5EED74BAF26B63FFFD09B5B1AA5B58DB5ACEBA5D8'// &
   '0760DE7B4654A9EC01762BC80DC60F4A2A9ADBDB5DF88B659E8371342988F333AC4C304E40003647539CF7E94570CA862B15372A'// &
   '2934BBF2AD77EAD9D986C1C6AF34DC5357B2D23B2D3AB6FA5CFFD9'
character(len=*), parameter :: FX_JCMYK = & !< 8 x 8, CMYK JPEG (Adobe), quality 90, PIL.
   'FFD8FFEE000E41646F626500640000000000FFDB0043000302020302020303030304030304050805050404050A070706080C0A0C'// &
   '0C0B0A0B0B0D0E12100D0E110E0B0B1016101113141515150C0F171816141812141514FFC000140800080008044311004D110059'// &
   '11004B1100FFC4001F0000010501010101010100000000000000000102030405060708090A0BFFC400B510000201030302040305'// &
   '0504040000017D01020300041105122131410613516107227114328191A1082342B1C11552D1F02433627282090A161718191A25'// &
   '262728292A3435363738393A434445464748494A535455565758595A636465666768696A737475767778797A838485868788898A'// &
   '92939495969798999AA2A3A4A5A6A7A8A9AAB2B3B4B5B6B7B8B9BAC2C3C4C5C6C7C8C9CAD2D3D4D5D6D7D8D9DAE1E2E3E4E5E6E7'// &
   'E8E9EAF1F2F3F4F5F6F7F8F9FAFFDA000E0443004D0059004B00003F00E7FE1BE9763F0A7F63EF195EDDDBDBCD71ABE987C3F676'// &
   '935CAC0D3CB783ECE7CBC825DA38E4926D8064AC2FCA8CB0C7D2348B18755B98F4CFD9E6E2F34D499D6D6E2EF5E58269620C763B'// &
   'C6B68E118AE0950EE0124066C64FB07ED5BF103FE3F3F79EBDEBF54EBFFFD9'
logical        :: test_passed(8) !< Per-check outcome.
integer(int32) :: cases = 0_int32 !< Cases checked.

test_passed = .false.
call reads_written_png(test_passed(1))
call reads_written_jpeg(test_passed(2))
call reads_independent(test_passed(3))
call reads_repository(test_passed(4))
call read_refusals(test_passed(5))
call writes_equal(test_passed(6))
call write_refusals(test_passed(7))
call decode_in_task(test_passed(8))
call remove_files()

write(output_unit, '(A,I0,A)') 'figure_test_image_paths: ', cases, ' cases checked'
write(output_unit, '(A,*(L2))') 'figure_test_image_paths checks:', test_passed
call expect_done()
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed)
if (.not. all(test_passed)) error stop 1

contains
   ! ---- the checks ---------------------------------------------------------------------------------------------------
   subroutine reads_written_png(ok)
   !< PNGs written by the encoder: 1 to 4 channels, 37 x 23, 1 x 1, 300 x 200 (noise: every filter).
   logical, intent(out)       :: ok         !< Outcome.
   integer(int8), allocatable :: p(:,:,:)   !< Pixels.
   integer(int32)             :: c, k       !< Channels, size.
   integer(int32), parameter  :: SIZES(2,3) = reshape([37, 23, 1, 1, 300, 200], [2, 3]) !< Sizes.
   character(len=:), allocatable :: path    !< File.

   ok = .true.
   do k = 1_int32, 3_int32
      do c = 1_int32, 4_int32
         call make_pixels(p, c, SIZES(1, k), SIZES(2, k), k == 3_int32)
         path = STEM//'w'//itoa(c)//'_'//itoa(k)//'.png.tmp'
         call write_fixture(path, p, 0_int32, ok)
         call compare_read(path, FIG_OK, ok)
      enddo
   enddo
   endsubroutine reads_written_png

   subroutine reads_written_jpeg(ok)
   !< JPEGs written by the encoder: 1 to 4 channels, qualities 1, 50, 90, 100, 64 x 48 and 13 x 7 (not whole blocks).
   logical, intent(out)          :: ok        !< Outcome.
   integer(int8), allocatable    :: p(:,:,:)  !< Pixels.
   integer(int32)                :: c, k, q   !< Channels, size, quality.
   integer(int32), parameter     :: SIZES(2,2) = reshape([64, 48, 13, 7], [2, 2]) !< Sizes.
   integer(int32), parameter     :: QUALITIES(4) = [1, 50, 90, 100]               !< Qualities.
   character(len=:), allocatable :: path      !< File.

   ok = .true.
   do k = 1_int32, 2_int32
      do c = 1_int32, 4_int32
         call make_pixels(p, c, SIZES(1, k), SIZES(2, k), .false.)
         do q = 1_int32, 4_int32
            path = STEM//'w'//itoa(c)//'_'//itoa(k)//'_'//itoa(QUALITIES(q))//'.jpg.tmp'
            call write_fixture(path, p, QUALITIES(q), ok)
            call compare_read(path, FIG_OK, ok)
         enddo
      enddo
   enddo
   endsubroutine reads_written_jpeg

   subroutine reads_independent(ok)
   !< The files embedded below (not FIGURE's encoder): every one decoded.
   logical, intent(out) :: ok !< Outcome.

   ok = .true.
   call compare_fixture('pal', FX_PAL, FIG_OK, ok)
   call compare_fixture('pal2', FX_PAL2, FIG_OK, ok)
   call compare_fixture('grey1', FX_GREY1, FIG_OK, ok)
   call compare_fixture('grey16', FX_GREY16, FIG_OK, ok)
   call compare_fixture('la', FX_LA, FIG_OK, ok)
   call compare_fixture('ilrgb', FX_ILRGB, FIG_OK, ok)
   call compare_fixture('ilrgba', FX_ILRGBA, FIG_OK, ok)
   call compare_fixture('rgb16', FX_RGB16, FIG_OK, ok)
   call compare_fixture('jprog', FX_JPROG, FIG_OK, ok)
   call compare_fixture('jgrey', FX_JGREY, FIG_OK, ok)
   call compare_fixture('j444', FX_J444, FIG_OK, ok)
   call compare_fixture('j422', FX_J422, FIG_OK, ok)
   call compare_fixture('jrst', FX_JRST, FIG_OK, ok)
   call compare_fixture('jcmyk', FX_JCMYK, FIG_OK, ok)
   endsubroutine reads_independent

   subroutine reads_repository(ok)
   !< Images of the repository (run from its root): the Open Graph card, a picture of the documentation, two goldens;
   !< status and size (their bytes change with the documentation and the goldens).
   logical, intent(out) :: ok !< Outcome.

   ok = .true.
   call compare_read('docs/public/og.png', FIG_OK, ok, pixels=.false.)
   call compare_read('docs/public/media/cb_dnd.png', FIG_OK, ok, pixels=.false.)
   call compare_read('src/tests/data/figure_test_pixels.golden.png', FIG_OK, ok, pixels=.false.)
   call compare_read('src/tests/data/figure_test_view3d_camera.golden.png', FIG_OK, ok, pixels=.false.)
   endsubroutine reads_repository

   subroutine read_refusals(ok)
   !< Every refusal of a read: status and message.
   logical, intent(out)       :: ok       !< Outcome.
   integer(int8), allocatable :: png(:)   !< A valid PNG's bytes (37 x 23 RGBA, written above).
   integer(int8), allocatable :: jpg(:)   !< A valid JPEG's bytes (64 x 48 RGB, quality 90).
   integer(int8), allocatable :: prog(:)  !< A progressive JPEG's bytes.
   integer(int8), allocatable :: b(:)     !< A damaged copy.
   integer(int32)             :: n, k     !< Sizes [bytes], counter.
   integer(int32)             :: cuts(5)  !< Lengths a file is cut to [bytes].

   ok = .true.
   call compare_read('', FIG_ERR_ARGUMENT, ok)
   call compare_read(STEM//'none.png.tmp', FIG_ERR_FAILED, ok)
   call compare_read('.', ANY_STATUS, ok)
   call write_bytes(STEM//'empty.tmp', [integer(int8) ::])
   call compare_read(STEM//'empty.tmp', FIG_ERR_ARGUMENT, ok)
   call write_bytes(STEM//'text.tmp', transfer('not an image, a line of text', [0_int8]))
   call compare_read(STEM//'text.tmp', FIG_ERR_ARGUMENT, ok)
   call write_bytes(STEM//'bmp.tmp', int([66, 77, 58, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0], int8))
   call compare_read(STEM//'bmp.tmp', FIG_ERR_ARGUMENT, ok)
   call write_bytes(STEM//'two.tmp', int([-1, -40], int8))
   call compare_read(STEM//'two.tmp', FIG_ERR_ARGUMENT, ok)
   png = read_bytes(STEM//'w4_1.png.tmp')
   jpg = read_bytes(STEM//'w3_1_90.jpg.tmp')
   prog = unhex(FX_JPROG)
   call write_bytes(STEM//'pngsig.tmp', png(1:8))
   call compare_read(STEM//'pngsig.tmp', FIG_ERR_ARGUMENT, ok)
   call write_bytes(STEM//'jpgsig.tmp', jpg(1:3))
   call compare_read(STEM//'jpgsig.tmp', FIG_ERR_ARGUMENT, ok)
   n = size(png, kind=int32)
   cuts = [20_int32, 33_int32, 50_int32, n / 2_int32, n - 12_int32] ! in IHDR, at IDAT, in IDAT, half, no IEND
   do k = 1_int32, 5_int32
      call write_bytes(STEM//'cut'//itoa(k)//'.png.tmp', png(1:cuts(k)))
      call compare_read(STEM//'cut'//itoa(k)//'.png.tmp', ANY_STATUS, ok)
   enddo
   b = png
   b(60:70) = not(b(60:70))                                         ! inside the first IDAT's deflate stream
   call write_bytes(STEM//'zlib.png.tmp', b)
   call compare_read(STEM//'zlib.png.tmp', ANY_STATUS, ok)
   b = png
   b(17:20) = int([1, 0, 0, 1], int8)                               ! IHDR width 2**24 + 1
   call write_bytes(STEM//'large.png.tmp', b)
   call compare_read(STEM//'large.png.tmp', FIG_ERR_ARGUMENT, ok)
   b = png
   b(17:20) = 0_int8                                                ! IHDR width 0
   call write_bytes(STEM//'zero.png.tmp', b)
   call compare_read(STEM//'zero.png.tmp', FIG_ERR_ARGUMENT, ok)
   n = size(jpg, kind=int32)
   cuts(1:3) = [40_int32, n / 2_int32, n - 2_int32] ! in the headers, half, no EOI
   do k = 1_int32, 3_int32
      call write_bytes(STEM//'cut'//itoa(k)//'.jpg.tmp', jpg(1:cuts(k)))
      call compare_read(STEM//'cut'//itoa(k)//'.jpg.tmp', ANY_STATUS, ok)
   enddo
   call write_bytes(STEM//'zeros.jpg.tmp', [-1_int8, -40_int8, -1_int8, [(0_int8, k = 1, 61)]])
   call compare_read(STEM//'zeros.jpg.tmp', FIG_ERR_ARGUMENT, ok)
   n = size(prog, kind=int32)
   ! a progressive JPEG cut anywhere after its frame header (SOF2) is decoded (FIG_OK) from coefficients stb_image
   ! never initialised, so two reads differ: status and size checked, not the bytes
   call write_bytes(STEM//'cut.prog.jpg.tmp', prog(1:n / 2))
   call compare_read(STEM//'cut.prog.jpg.tmp', FIG_OK, ok, pixels=.false.)
   call write_bytes(STEM//'cut2.prog.jpg.tmp', prog(1:170))      ! inside its frame header: refused
   call compare_read(STEM//'cut2.prog.jpg.tmp', FIG_ERR_ARGUMENT, ok)
   endsubroutine read_refusals

   subroutine writes_equal(ok)
   !< The files written: PNG of 1 to 4 channels (37 x 23, 1 x 1, 300 x 200 of noise), JPEG of 1 to 4 channels at
   !< qualities 1, 50, 75, 100 (64 x 48, 13 x 7, 300 x 200): their sizes and digests.
   logical, intent(out)          :: ok       !< Outcome.
   integer(int8), allocatable, target :: p(:,:,:) !< Pixels.
   integer(int32)                :: c, k, q  !< Channels, size, quality.
   integer(int32), parameter     :: SIZES(2,3) = reshape([37, 23, 1, 1, 300, 200], [2, 3]) !< PNG sizes.
   integer(int32), parameter     :: JSIZES(2,3) = reshape([64, 48, 13, 7, 300, 200], [2, 3]) !< JPEG sizes.
   integer(int32), parameter     :: QUALITIES(4) = [1, 50, 75, 100] !< Qualities.

   ok = .true.
   do k = 1_int32, 3_int32
      do c = 1_int32, 4_int32
         call make_pixels(p, c, SIZES(1, k), SIZES(2, k), k == 3_int32)
         call compare_write(STEM//'out.png.tmp', c_loc(p), c, SIZES(1, k), SIZES(2, k), 0_int32, FIG_OK, ok)
         call make_pixels(p, c, JSIZES(1, k), JSIZES(2, k), k == 3_int32)
         do q = 1_int32, 4_int32
            call compare_write(STEM//'out.jpg.tmp', c_loc(p), c, JSIZES(1, k), JSIZES(2, k), QUALITIES(q), FIG_OK, ok)
         enddo
      enddo
   enddo
   endsubroutine writes_equal

   subroutine write_refusals(ok)
   !< Every refusal of a write: status and message.
   logical, intent(out)               :: ok      !< Outcome.
   integer(int8), allocatable, target :: p(:,:,:) !< Pixels.
   character(len=*), parameter        :: F = STEM//'refused.png.tmp' !< File.

   ok = .true.
   call make_pixels(p, 4_int32, 8_int32, 8_int32, .false.)
   call compare_write('', c_loc(p), 4_int32, 8_int32, 8_int32, 0_int32, FIG_ERR_ARGUMENT, ok)
   call compare_write(F, c_loc(p), 0_int32, 8_int32, 8_int32, 0_int32, FIG_ERR_ARGUMENT, ok)
   call compare_write(F, c_loc(p), 5_int32, 8_int32, 8_int32, 0_int32, FIG_ERR_ARGUMENT, ok)
   call compare_write(F, c_loc(p), 4_int32, 0_int32, 8_int32, 0_int32, FIG_ERR_ARGUMENT, ok)
   call compare_write(F, c_loc(p), 4_int32, 8_int32, -1_int32, 0_int32, FIG_ERR_ARGUMENT, ok)
   call compare_write(F, c_loc(p), 4_int32, 8_int32, 8_int32, -1_int32, FIG_ERR_ARGUMENT, ok)
   call compare_write(F, c_loc(p), 4_int32, 8_int32, 8_int32, 101_int32, FIG_ERR_ARGUMENT, ok)
   call compare_write(F, c_null_ptr, 4_int32, 2_int32**29, 1_int32, 0_int32, FIG_ERR_ARGUMENT, ok) ! never read
   call compare_write('figure-test-image-paths-no-such-folder/x.png', c_loc(p), 4_int32, 8_int32, 8_int32, 0_int32, &
                      FIG_ERR_FAILED, ok)
   call compare_write('.', c_loc(p), 4_int32, 8_int32, 8_int32, 90_int32, FIG_ERR_FAILED, ok)
   endsubroutine write_refusals

   subroutine decode_in_task(ok)
   !< A task reads a 300 x 200 PNG and a PNG cut short 200 times each (the public `fig_read_image`) while the main
   !< thread reads a JPEG with a zeroed header through the seam: every read the pixels the seam read before, every
   !< refusal its own message.
   logical, intent(out)          :: ok           !< Outcome.
   type(task_object)             :: t            !< Task.
   type(decode_job)              :: job          !< What the task is given.
   class(*), allocatable         :: data         !< Its result.
   type(c_ptr)                   :: p            !< Pixels.
   integer(c_int)                :: w, h, s      !< Size, status.
   integer(int8), pointer        :: q(:,:,:)     !< The seam's pixels.
   character(len=:), allocatable :: bad_jpeg     !< The main thread's message expected.
   integer(int32)                :: main_reads   !< The main thread's reads.
   integer(int32)                :: main_own     !< Its refusals with its own message.
   integer(int32)                :: st           !< Status.

   ok = .false.
   job%path = STEM//'w4_3.png.tmp' ! component by component (nvfortran, ifx: see figure_test_images)
   job%bad = STEM//'cut2.png.tmp'
   job%times = 200_int32
   s = img_read(trim(job%path), p, w, h)
   if (s /= FIG_OK) return
   call c_f_pointer(p, q, [4, int(w), int(h)])
   job%expected = q
   call img_free(p)
   s = img_read(trim(job%bad), p, w, h)
   job%message = 'fig_read_image: '//figure_last_error()
   s = img_read(STEM//'zeros.jpg.tmp', p, w, h)
   bad_jpeg = figure_last_error()
   call expect('task: the corrupt PNG''s message', trim(job%message))
   call expect('task: the zeroed JPEG''s message', bad_jpeg)
   call t%start(decode_work, job, stat=st)
   if (st /= FIG_OK) return
   main_reads = 0_int32
   main_own = 0_int32
   do while (.not. t%done())
      s = img_read(STEM//'zeros.jpg.tmp', p, w, h)
      main_reads = main_reads + 1_int32
      if (s == FIG_ERR_ARGUMENT .and. figure_last_error() == bad_jpeg) main_own = main_own + 1_int32
      if (main_reads > 100000000_int32) exit
   enddo
   call t%result(data, stat=st)
   select type (data)
   type is (decode_job)
      ok = st == FIG_OK .and. data%equal == 200_int32 .and. data%refused == 200_int32 .and. main_own == main_reads
      write(output_unit, '(A,3(1X,I0),A,I0,A)') 'task: equal reads, own refusals, main reads', data%equal, &
                                                data%refused, main_reads, ' (', main_own, ' its own message)'
   endselect
   cases = cases + 1_int32
   endsubroutine decode_in_task

   ! ---- the checks of a case --------------------------------------------------------------------------------------------
   subroutine compare_read(path, expect_status, ok, pixels)
   !< `path` read by the seam: its status, size and decoded bytes (a digest) or message recorded; the status
   !< `expect_status` (unless ANY_STATUS).
   character(len=*), intent(in)           :: path          !< File.
   integer(c_int),   intent(in)           :: expect_status !< Status expected.
   logical,          intent(inout)        :: ok            !< Outcome, and-ed.
   logical,          intent(in), optional :: pixels        !< Record the decoded bytes (default); not when stb_image's
                                                           !< own output is undefined (two reads differ), nor for the
                                                           !< repository's files (their bytes change).
   type(c_ptr)                     :: pf           !< Pixels.
   integer(c_int)                  :: sf           !< Status.
   integer(c_int)                  :: wf, hf       !< Size.
   character(len=:), allocatable   :: mf           !< Message.
   integer(int8), pointer          :: bf(:)        !< Bytes.
   logical                         :: same         !< As expected.
   logical                         :: bytes        !< Record the bytes.

   call clear_error()
   sf = img_read(path, pf, wf, hf)
   mf = figure_last_error()
   same = (sf == FIG_OK) .eqv. c_associated(pf)
   bytes = .true.
   if (present(pixels)) bytes = pixels
   if (sf == FIG_OK .and. bytes) then
      call c_f_pointer(pf, bf, [4_int64 * int(wf, int64) * int(hf, int64)])
      call expect('read '//path, read_value(sf, wf, hf, bf, mf))
   else
      call expect('read '//path, read_value(sf, wf, hf, message=mf))
   endif
   if (expect_status /= ANY_STATUS) same = same .and. sf == expect_status
   if (c_associated(pf)) call img_free(pf)
   cases = cases + 1_int32
   if (sf /= FIG_OK) write(output_unit, '(A,I0,A)') 'read refused (', sf, '): '//mf
   if (.not. same) write(error_unit, '(A,3(1X,I0),3A)') 'read unexpected: '//path//': status, size', sf, wf, hf, &
                                                       ', "', mf, '"'
   ok = ok .and. same
   endsubroutine compare_read

   subroutine compare_fixture(name, hex, expect, ok)
   !< An embedded file written, then read as `compare_read`.
   character(len=*), intent(in)    :: name   !< Its name.
   character(len=*), intent(in)    :: hex    !< Its bytes, hexadecimal.
   integer(c_int),   intent(in)    :: expect !< Status expected.
   logical,          intent(inout) :: ok     !< Outcome, and-ed.

   call write_bytes(STEM//'fx_'//name//'.tmp', unhex(hex))
   call compare_read(STEM//'fx_'//name//'.tmp', expect, ok)
   endsubroutine compare_fixture

   subroutine compare_write(path, pixels, channels, width, height, quality, expect_status, ok)
   !< Pixels written by the seam to `path`: its status, and the file's size and digest or the message, recorded; the
   !< status `expect_status`.
   character(len=*), intent(in)    :: path          !< File.
   type(c_ptr),      intent(in)    :: pixels        !< Pixels.
   integer(int32),   intent(in)    :: channels      !< Channels.
   integer(int32),   intent(in)    :: width         !< Width [pixels].
   integer(int32),   intent(in)    :: height        !< Height [pixels].
   integer(int32),   intent(in)    :: quality       !< 0 PNG, 1-100 JPEG.
   integer(c_int),   intent(in)    :: expect_status !< Status expected.
   logical,          intent(inout) :: ok            !< Outcome, and-ed.
   integer(c_int)                  :: sf            !< Status.
   character(len=:), allocatable   :: mf            !< Message.
   integer(int8), allocatable      :: ff(:)         !< File.
   logical                         :: same          !< As expected.

   call clear_error()
   sf = img_write(path, pixels, int(channels, c_int), int(width, c_int), int(height, c_int), int(quality, c_int))
   mf = figure_last_error()
   allocate(ff(0))
   if (sf == FIG_OK) then
      ff = read_bytes(path)
      call remove_file(path)
   endif
   call expect('write '//path//' c'//itoa(channels)//' '//itoa(width)//'x'//itoa(height)//' q'//itoa(quality), &
               write_value(sf, ff, mf))
   same = sf == expect_status
   if (same .and. sf == FIG_OK) same = size(ff) > 0
   cases = cases + 1_int32
   if (sf /= FIG_OK .and. same) write(output_unit, '(A,I0,A)') 'write refused (', sf, '): '//mf
   if (.not. same) write(error_unit, '(A,5(1X,I0),3A)') 'write unexpected: '//path//': channels, size, quality, '// &
                                                       'status', channels, width, height, quality, sf, ', "', mf, '"'
   ok = ok .and. same
   endsubroutine compare_write


   ! ---- the recorded values -----------------------------------------------------------------------------------------
   function read_value(status, width, height, bytes, message) result(v)
   !< A read's recorded value: its status and size, then the decoded bytes' digest (`bytes` given) or, for a refusal,
   !< its message (not for FIG_ERR_FAILED: the system's reason, which differs between platforms).
   integer(c_int),          intent(in)           :: status   !< Status.
   integer(c_int),          intent(in)           :: width    !< Width [pixels].
   integer(c_int),          intent(in)           :: height   !< Height [pixels].
   integer(int8),           intent(in), optional :: bytes(:) !< Decoded bytes.
   character(len=*),        intent(in)           :: message  !< Message.
   character(len=:), allocatable                 :: v        !< Value.

   v = itoa(int(status, int32))//' '//itoa(int(width, int32))//'x'//itoa(int(height, int32))
   if (present(bytes)) then
      v = v//' '//digest(bytes)
   elseif (status /= FIG_OK .and. status /= FIG_ERR_FAILED) then
      v = v//' '//message
   endif
   endfunction read_value

   function write_value(status, bytes, message) result(v)
   !< A write's recorded value: its status, then the file's size and digest or, for a refusal, its message (not for
   !< FIG_ERR_FAILED: the system's reason).
   integer(c_int),   intent(in)    :: status   !< Status.
   integer(int8),    intent(in)    :: bytes(:) !< The file written.
   character(len=*), intent(in)    :: message  !< Message.
   character(len=:), allocatable   :: v        !< Value.

   v = itoa(int(status, int32))
   if (status == FIG_OK) then
      v = v//' '//itoa(size(bytes, kind=int32))//' '//digest(bytes)
   elseif (status /= FIG_ERR_FAILED) then
      v = v//' '//message
   endif
   endfunction write_value

   function digest(bytes) result(d)
   !< 64 bits of digest of bytes: FNV-1a (32-bit) from two offset bases, in hexadecimal.
   integer(int8), intent(in) :: bytes(:)  !< Bytes.
   character(len=16)         :: d         !< Digest.
   integer(int64), parameter :: PRIME = 16777619_int64, MASK = 4294967295_int64 !< FNV-1a's prime, 32 bits.
   integer(int64)            :: h1, h2    !< Hashes.
   integer(int64)            :: k         !< Byte.

   h1 = 2166136261_int64
   h2 = 3735928559_int64
   do k = 1_int64, size(bytes, kind=int64)
      h1 = iand(ieor(h1, iand(int(bytes(k), int64), 255_int64)) * PRIME, MASK)
      h2 = iand(ieor(h2, iand(int(bytes(k), int64), 255_int64)) * PRIME, MASK)
   enddo
   write(d, '(2Z8.8)') h1, h2
   endfunction digest

   ! ---- helpers ------------------------------------------------------------------------------------------------------
   subroutine clear_error()
   !< The last error emptied (a stale message must not pass for a new one).
   call hub_last_error_set('')
   endsubroutine clear_error

   subroutine write_fixture(path, p, quality, ok)
   !< Pixels written by the seam's encoder (a fixture).
   character(len=*),           intent(in)    :: path     !< File.
   integer(int8),              intent(in), target, contiguous :: p(:,:,:) !< Pixels.
   integer(int32),             intent(in)    :: quality  !< 0 PNG, 1-100 JPEG.
   logical,                    intent(inout) :: ok       !< Outcome, and-ed.
   integer(c_int)                            :: s        !< Status.

   s = img_write(path, c_loc(p), int(size(p, 1), c_int), int(size(p, 2), c_int), int(size(p, 3), c_int), &
                 int(quality, c_int))
   if (s /= FIG_OK) write(error_unit, '(A)') 'fixture not written: '//path//': '//figure_last_error()
   ok = ok .and. s == FIG_OK
   endsubroutine write_fixture

   subroutine make_pixels(p, channels, width, height, noise)
   !< Pixels(channels, width, height): smooth gradients with a sharp diagonal, or noise (an LCG).
   integer(int8), allocatable, intent(inout) :: p(:,:,:) !< Pixels.
   integer(int32),             intent(in)    :: channels !< Channels.
   integer(int32),             intent(in)    :: width    !< Width [pixels].
   integer(int32),             intent(in)    :: height   !< Height [pixels].
   logical,                    intent(in)    :: noise    !< Noise.
   integer(int32)                            :: c, i, j  !< Channel, column, row.
   integer(int64)                            :: r        !< LCG state.

   if (allocated(p)) deallocate(p)
   allocate(p(channels, width, height))
   r = 12345_int64
   do j = 1_int32, height
      do i = 1_int32, width
         do c = 1_int32, channels
            if (noise) then
               r = modulo(r * 1103515245_int64 + 12345_int64, 2147483648_int64)
               p(c, i, j) = byte(int(modulo(r / 65536_int64, 256_int64), int32))
            else
               p(c, i, j) = byte(modulo(c * 61_int32 + i * 7_int32 + j * 5_int32 * c + &
                                        merge(90_int32, 0_int32, i == j), 256_int32))
            endif
         enddo
      enddo
   enddo
   endsubroutine make_pixels

   elemental function byte(v) result(b)
   !< The byte of a value 0-255 (128-255 as -128..-1).
   integer(int32), intent(in) :: v !< Value.
   integer(int8)              :: b !< Byte.

   b = int(v - merge(256_int32, 0_int32, v > 127_int32), int8)
   endfunction byte

   pure function unhex(h) result(b)
   !< The bytes of a hexadecimal text (upper case).
   character(len=*), intent(in) :: h               !< Text.
   integer(int8)                :: b(len(h) / 2)   !< Bytes.
   integer(int32)               :: i               !< Byte.
   character(len=*), parameter  :: DIGITS = '0123456789ABCDEF' !< Digits.

   do i = 1_int32, len(h, int32) / 2_int32
      b(i) = byte(16_int32 * (index(DIGITS, h(2 * i - 1:2 * i - 1)) - 1_int32) + &
                  index(DIGITS, h(2 * i:2 * i)) - 1_int32)
   enddo
   endfunction unhex

   function itoa(i) result(s)
   !< An integer as text.
   integer(int32), intent(in)    :: i   !< Value.
   character(len=:), allocatable :: s   !< Text.
   character(len=16)             :: buf !< Buffer.

   write(buf, '(I0)') i
   s = trim(buf)
   endfunction itoa

   subroutine write_bytes(path, bytes)
   !< `bytes` as the whole file `path`.
   character(len=*), intent(in) :: path     !< File.
   integer(int8),    intent(in) :: bytes(:) !< Contents.
   integer(int32)               :: u        !< Unit.

   open(newunit=u, file=path, access='stream', form='unformatted', status='replace', action='write')
   if (size(bytes) > 0) write(u) bytes
   close(u)
   endsubroutine write_bytes

   function read_bytes(path) result(bytes)
   !< The whole file `path` (empty if it cannot be read).
   character(len=*), intent(in) :: path     !< File.
   integer(int8), allocatable   :: bytes(:) !< Contents.
   integer(int32)               :: u, n, ios !< Unit, size, status.

   allocate(bytes(0))
   open(newunit=u, file=path, access='stream', form='unformatted', status='old', action='read', iostat=ios)
   if (ios /= 0_int32) return
   inquire(unit=u, size=n)
   deallocate(bytes)
   allocate(bytes(max(n, 0_int32)))
   if (n > 0_int32) read(u, iostat=ios) bytes
   close(u)
   endfunction read_bytes

   subroutine remove_file(path)
   !< Remove the file `path` if it exists.
   character(len=*), intent(in) :: path   !< File.
   integer(int32)               :: u, ios !< Unit, status.

   open(newunit=u, file=path, status='old', iostat=ios)
   if (ios == 0_int32) close(u, status='delete', iostat=ios)
   endsubroutine remove_file

   subroutine remove_files()
   !< The temporary files removed.
   integer(int32)              :: c, k, q !< Channels, size, quality.
   integer(int32), parameter   :: QUALITIES(4) = [1, 50, 90, 100] !< The JPEG fixtures' qualities.
   character(len=8), parameter :: FX(14) = [character(len=8) :: 'pal', 'pal2', 'grey1', 'grey16', 'la', 'ilrgb', &
                                            'ilrgba', 'rgb16', 'jprog', 'jgrey', 'j444', 'j422', 'jrst', 'jcmyk']
   character(len=17), parameter :: OTHERS(14) = [character(len=17) :: 'empty.tmp', 'text.tmp', 'bmp.tmp', 'two.tmp', &
                                                 'pngsig.tmp', 'jpgsig.tmp', 'zlib.png.tmp', 'large.png.tmp', &
                                                 'zero.png.tmp', 'zeros.jpg.tmp', 'cut.prog.jpg.tmp', 'out.png.tmp', &
                                                 'out.jpg.tmp', 'cut2.prog.jpg.tmp']

   do k = 1_int32, 3_int32
      do c = 1_int32, 4_int32
         call remove_file(STEM//'w'//itoa(c)//'_'//itoa(k)//'.png.tmp')
         do q = 1_int32, 4_int32
            call remove_file(STEM//'w'//itoa(c)//'_'//itoa(k)//'_'//itoa(QUALITIES(q))//'.jpg.tmp')
         enddo
      enddo
   enddo
   do k = 1_int32, 14_int32
      call remove_file(STEM//'fx_'//trim(FX(k))//'.tmp')
   enddo
   do k = 1_int32, 14_int32
      call remove_file(STEM//trim(OTHERS(k)))
   enddo
   do k = 1_int32, 5_int32
      call remove_file(STEM//'cut'//itoa(k)//'.png.tmp')
      call remove_file(STEM//'cut'//itoa(k)//'.jpg.tmp')
   enddo
   call remove_file(STEM//'refused.png.tmp')
   endsubroutine remove_files
endprogram figure_test_image_paths
