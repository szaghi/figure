!< figure_test_ui_table_state, figure_test_ui_table's state and checks (its frame hook is a module procedure).
module figure_test_ui_table_state
!< figure_test_ui_table_state, figure_test_ui_table's state and checks (its frame hook is a module procedure).
!<
!< szaghi/figure#15 P21 (tables and the list clipper), Implementation B against Dear ImGui. A headless application runs
!< NF frames; before each frame the same scripted mouse and key events are queued to Dear ImGui's IO and to B's
!< context, and the same UI is built on both sides in three windows:
!<
!< - "Files": FIGURE's file dialog table as `native/figure_files.cpp` builds it (`Sortable | ScrollY | RowBg |
!<   BordersOuter | Resizable | SizingFixedFit`, a fixed height, the header row frozen, a stretched and two fixed
!<   columns with user IDs, a headers row of `TableHeader(TableGetColumnName(c))`, the sort specs read and cleared, the
!<   rows through a list clipper: `Selectable(SpanAllColumns | AllowDoubleClick)`, text drawn into the window's list,
!<   disabled rows, `TextDisabled` cells);
!< - "Matrix": the sizing policies (`SizingFixedFit` with `NoHostExtendX`, `SizingFixedSame`, `SizingStretchProp`,
!<   whose first frame hits FIGURE's patch for #11, ocornut/imgui#8718: every auto width is 0, and `SizingStretchSame`
!<   with `PadOuterX` and the inner horizontal borders), and the table `ig_begin_table` builds (borders, row
!<   background, resizable, sortable with `SortMulti` and `SortTristate`, hideable, reorderable,
!<   `HighlightHoveredColumn`; stretched columns of weights 1 and 2, a fixed one, one hidden by default), its row and
!<   cell colours (`TableSetBgColor`), its hovered column, columns hidden and shown by the program
!<   (`TableSetColumnEnabled`);
!< - "Scroll": a table scrolling on both axes (`ScrollX | ScrollY`) with a column and a row frozen
!<   (`TableSetupScrollFreeze(1, 1)`), reorderable, its rows through a list clipper.
!<
!< The mouse resizes columns by their borders (fixed, stretched, in a scrolled table), auto-fits one by a double click,
!< reorders columns by dragging their headers, sorts by clicking headers (Shift for a second key, a third click for no
!< order), scrolls the tables (both axes: the frozen rows and columns take effect), picks and double-clicks rows. At
!< one frame both sides load the same ini text with other widths and orders (the tables reload their settings). The
!< api table's context menu is opened by a right click on a header (its sizing items, the "Reset" menu, the columns'
!< visibility items: figure_ui_menu's menu items), an item hovered, a column's visibility toggled from it, the menu
!< closed by a click outside.
!<
!< Compared on each frame: after each `EndTable` the whole table as Dear ImGui keeps it (`ImGuiTable` and its
!< `ImGuiTableColumn`s read at their offsets: rects, widths, positions, clip rects, contents' extents, display orders,
!< visibility, sort orders and directions, auto-fit queues, draw channels, hovered and resized columns, frozen counts,
!< row positions, the instance's heights), the sort specs (`TableGetSortSpecs`: keys, directions, user IDs, dirty),
!< every `TableNextColumn` / `TableSetColumnIndex` result, the hovered column and each column's flags
!< (`TableGetColumnFlags`), the columns' names, the clippers' steps, each item's rect and queries; after each frame's
!< `Render` Dear ImGui's draw data against B's frame (lists, commands, indices, vertices to the bit, texture
!< coordinates mapped through each atlas), then the pictures drawn by figure_render_cpu (no channel may differ by
!< more than 2); at frames F_INI and NF Dear ImGui's ini text's `[Table]` sections against B's (`ui_settings_save`,
!< the session date line left out), and FIGURE's INI (figure_ui_settings, FiNeR) of the tables read back into B to the
!< same `[Table]` text.
!< The items avoid a lowercase `h` (the atlas residual of figure_test_ui_value's header); Dear ImGui's icon font is not
!< loaded: the files' icons are letters.
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_f_pointer, c_float, c_funloc, c_int, c_int16_t, &
                                        c_int32_t, c_int64_t, c_int8_t, c_intptr_t, c_loc, c_long_long, c_null_char, &
                                        c_null_funptr, c_null_ptr, c_ptr, c_size_t
use, intrinsic :: iso_fortran_env, only : int8, int16, int32, int64, output_unit, real64
use figure, only : app_object
use figure_c_native, only : fig_set_frame_hook, fig_image_write
use figure_cimgui, only : im_vec2, im_texture_ref, igBegin, igEnd, igCalcTextSize, igGetDrawListSharedData, igGetFont, &
                          igGetFontSize, igGetIO_Nil, igGetStyleColorVec4, igGetStyle, igSetNextWindowPos,             &
                          igSetNextWindowSize, igTextUnformatted, igSelectable_Bool, igIsItemHovered, igIsItemActive,  &
                          igIsItemClicked, igIsItemVisible, igGetItemRectMin, igGetItemRectMax, igPushID_Int, igPopID, &
                          igBeginTable, igEndTable, igTableSetupColumn, igTableSetupScrollFreeze, igTableHeadersRow,   &
                          igTableHeader, igTableNextRow, igTableNextColumn, igTableSetColumnIndex, igTableGetSortSpecs, &
                          igTableSetBgColor, igTableGetHoveredColumn, igTableGetColumnFlags, igTableSetColumnEnabled,  &
                          igTableGetColumnName_Int, igGetID_Str, igGetWindowDrawList,                                  &
                          igPushStyleColor_U32, igPopStyleColor, igSaveIniSettingsToMemory, igGetCursorScreenPos,      &
                          igBeginDisabled, igEndDisabled, igGetWindowDpiScale, igGetColorU32_Col,                      &
                          igLoadIniSettingsFromMemory, igIsMouseDoubleClicked_Nil, igGetCursorPos
use figure_cimgui_enums, only : ImGuiCond_FirstUseEver, ImGuiWindowFlags_NoDocking, ImGuiCol_COUNT, ImGuiCol_Text,     &
                                ImGuiCol_TextDisabled, ImGuiCol_PlotLines, ImGuiCol_CheckMark,                        &
                                ImGuiTableFlags_Sortable, ImGuiTableFlags_ScrollY, ImGuiTableFlags_ScrollX,            &
                                ImGuiTableFlags_RowBg, ImGuiTableFlags_BordersOuter, ImGuiTableFlags_Resizable,        &
                                ImGuiTableFlags_SizingFixedFit, ImGuiTableFlags_SizingFixedSame,                      &
                                ImGuiTableFlags_SizingStretchProp, ImGuiTableFlags_SizingStretchSame,                 &
                                ImGuiTableFlags_NoHostExtendX, ImGuiTableFlags_PadOuterX, ImGuiTableFlags_BordersInnerH, &
                                ImGuiTableFlags_Borders, ImGuiTableFlags_Hideable, ImGuiTableFlags_Reorderable,        &
                                ImGuiTableFlags_SortMulti, ImGuiTableFlags_SortTristate,                              &
                                ImGuiTableFlags_HighlightHoveredColumn, ImGuiTableFlags_BordersV,                     &
                                ImGuiTableColumnFlags_WidthStretch, ImGuiTableColumnFlags_WidthFixed,                 &
                                ImGuiTableColumnFlags_DefaultSort, ImGuiTableColumnFlags_DefaultHide,                 &
                                ImGuiTableColumnFlags_PreferSortDescending, ImGuiTableColumnFlags_NoHide,             &
                                ImGuiTableRowFlags_Headers, ImGuiTableBgTarget_RowBg1, ImGuiTableBgTarget_CellBg,     &
                                ImGuiSelectableFlags_SpanAllColumns, ImGuiSelectableFlags_AllowDoubleClick,           &
                                ImGuiMod_Shift
use figure_render, only : render_frame, render_texture
use figure_render_cpu, only : cpu_renderer
use figure_render_imgui, only : render_frame_from_imgui
use figure_ui_atlas, only : font_config, atlas_init, atlas_add_font, atlas_set_density, atlas_baked, atlas_rect, &
                            atlas_find_glyph
use figure_ui_clipper
use figure_ui_context
use figure_ui_io, only : io_add_mouse_button, io_add_mouse_pos, io_add_mouse_wheel, io_add_key
use figure_ui_layout, only : ui_get_cursor_screen_pos, ui_get_cursor_pos
use figure_ui_render, only : ui_render, ui_set_font, ui_texture_of, ui_add_text, ui_color_u32
use figure_ui_settings, only : ui_settings_save_string, ui_settings_load_string
use figure_ui_stack, only : ui_push_style_color, ui_pop_style_color
use figure_ui_style, only : style_default_theme
use figure_ui_table
use figure_ui_table_data, only : ui_table, ui_table_column
use figure_ui_widgets, only : ui_text
use figure_ui_widgets_basic, only : ui_selectable
use figure_ui_window

implicit none
private
public :: run

type, bind(C) :: im_vector
   !< `ImVector`: size, capacity, data.
   integer(c_int) :: size = 0_c_int     !< Size.
   integer(c_int) :: capacity = 0_c_int !< Capacity.
   type(c_ptr)    :: data               !< Data.
endtype im_vector

type, bind(C) :: dear_atlas
   !< `ImFontAtlas`'s first members (imgui.h, 1.93).
   integer(c_int)     :: flags, tex_desired_format, tex_glyph_padding !< Flags, format, padding.
   integer(c_int)     :: tex_min_w, tex_min_h, tex_max_w, tex_max_h  !< Texture limits.
   type(c_ptr)        :: user_data                                   !< UserData.
   type(c_ptr)        :: texref_data                                 !< TexRef._TexData.
   integer(c_int64_t) :: texref_id                                   !< TexRef._TexID.
   type(c_ptr)        :: tex_data                                    !< TexData.
endtype dear_atlas

type, bind(C) :: dear_font
   !< `ImFont`'s first members.
   type(c_ptr)        :: last_baked, owner_atlas  !< LastBaked, OwnerAtlas.
   integer(c_int)     :: flags                    !< Flags.
   real(c_float)      :: density                  !< CurrentRasterizerDensity.
   integer(c_int)     :: font_id                  !< FontId.
   real(c_float)      :: legacy_size              !< LegacySize.
   type(im_vector)    :: sources                  !< Sources.
endtype dear_font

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
endtype dear_config

type, bind(C) :: dear_glyph
   !< `ImFontGlyph`.
   integer(c_int) :: bits                   !< Colored:1, Visible:1, SourceIdx:4, Codepoint:26.
   real(c_float)  :: adv, x0, y0, x1, y1    !< AdvanceX, X0, Y0, X1, Y1.
   real(c_float)  :: u0, v0, u1, v1         !< U0, V0, U1, V1.
   integer(c_int) :: pack_id                !< PackId.
endtype dear_glyph

type, bind(C) :: dear_texture
   !< `ImTextureData`'s first members.
   integer(c_int)     :: unique_id, status         !< UniqueID, Status.
   type(c_ptr)        :: backend_data, queue_data  !< BackendUserData, QueueUserData.
   integer(c_int64_t) :: tex_id                    !< TexID.
   integer(c_int)     :: format, width, height, bpp !< Format, Width, Height, BytesPerPixel.
   type(c_ptr)        :: pixels                    !< Pixels.
endtype dear_texture

type, bind(C) :: im_rect
   !< `ImRect`, by value.
   real(c_float) :: x0, y0, x1, y1 !< Min, max.
endtype im_rect

type, bind(C) :: dear_shared
   !< `ImDrawListSharedData`'s first members.
   real(c_float) :: uv_white(2)           !< TexUvWhitePixel.
   type(c_ptr)   :: uv_lines, uv_corners  !< TexUvLines, TexUvCorners.
endtype dear_shared

interface
   subroutine ImGuiIO_AddMousePosEvent(self, x, y) bind(C, name='ImGuiIO_AddMousePosEvent')
   !< ImGuiIO::AddMousePosEvent, imgui.h.
   import :: c_float, c_ptr
   implicit none
   type(c_ptr),   value :: self !< C `ImGuiIO*`.
   real(c_float), value :: x    !< C `float`.
   real(c_float), value :: y    !< C `float`.
   endsubroutine ImGuiIO_AddMousePosEvent

   subroutine ImGuiIO_AddMouseButtonEvent(self, button, down) bind(C, name='ImGuiIO_AddMouseButtonEvent')
   !< ImGuiIO::AddMouseButtonEvent, imgui.h.
   import :: c_bool, c_int, c_ptr
   implicit none
   type(c_ptr),     value :: self   !< C `ImGuiIO*`.
   integer(c_int),  value :: button !< C `int`.
   logical(c_bool), value :: down   !< C `bool`.
   endsubroutine ImGuiIO_AddMouseButtonEvent

   subroutine ImGuiIO_AddMouseWheelEvent(self, wheel_x, wheel_y) bind(C, name='ImGuiIO_AddMouseWheelEvent')
   !< ImGuiIO::AddMouseWheelEvent, imgui.h.
   import :: c_float, c_ptr
   implicit none
   type(c_ptr),   value :: self    !< C `ImGuiIO*`.
   real(c_float), value :: wheel_x !< C `float`.
   real(c_float), value :: wheel_y !< C `float`.
   endsubroutine ImGuiIO_AddMouseWheelEvent

   function ImFont_GetFontBaked(self, size, density) result(res) bind(C, name='ImFont_GetFontBaked')
   !< `ImFont::GetFontBaked`.
   import :: c_float, c_ptr
   implicit none
   type(c_ptr), value   :: self    !< Font.
   real(c_float), value :: size    !< Size.
   real(c_float), value :: density !< Density (-1: the font's).
   type(c_ptr)          :: res     !< `ImFontBaked*`.
   endfunction ImFont_GetFontBaked

   function ImFontBaked_FindGlyph(self, c) result(res) bind(C, name='ImFontBaked_FindGlyph')
   !< `ImFontBaked::FindGlyph`.
   import :: c_int16_t, c_ptr
   implicit none
   type(c_ptr), value        :: self !< Baked size.
   integer(c_int16_t), value :: c    !< Code point (`ImWchar`).
   type(c_ptr)               :: res  !< `ImFontGlyph*`.
   endfunction ImFontBaked_FindGlyph

   function ImFontBaked_IsGlyphLoaded(self, c) result(res) bind(C, name='ImFontBaked_IsGlyphLoaded')
   !< `ImFontBaked::IsGlyphLoaded`.
   import :: c_bool, c_int16_t, c_ptr
   implicit none
   type(c_ptr), value        :: self !< Baked size.
   integer(c_int16_t), value :: c    !< Code point (`ImWchar`).
   logical(c_bool)           :: res  !< Loaded.
   endfunction ImFontBaked_IsGlyphLoaded
endinterface


type, bind(C) :: dear_clipper
   !< `ImGuiListClipper`'s first members.
   integer(c_int) :: display_start !< DisplayStart.
   integer(c_int) :: display_end   !< DisplayEnd.
endtype dear_clipper

interface
   function ImGuiListClipper_ImGuiListClipper() result(res) bind(C, name='ImGuiListClipper_ImGuiListClipper')
   !< `ImGuiListClipper::ImGuiListClipper()`.
   import :: c_ptr
   implicit none
   type(c_ptr) :: res !< Clipper.
   endfunction ImGuiListClipper_ImGuiListClipper

   subroutine ImGuiListClipper_destroy(self) bind(C, name='ImGuiListClipper_destroy')
   !< `ImGuiListClipper::~ImGuiListClipper()`.
   import :: c_ptr
   implicit none
   type(c_ptr), value :: self !< Clipper.
   endsubroutine ImGuiListClipper_destroy

   subroutine ImGuiListClipper_Begin(self, items_count, items_height) bind(C, name='ImGuiListClipper_Begin')
   !< `ImGuiListClipper::Begin`.
   import :: c_float, c_int, c_ptr
   implicit none
   type(c_ptr),    value :: self         !< Clipper.
   integer(c_int), value :: items_count  !< Items.
   real(c_float),  value :: items_height !< Height.
   endsubroutine ImGuiListClipper_Begin

   subroutine ImGuiListClipper_IncludeItemByIndex(self, item_index) bind(C, name='ImGuiListClipper_IncludeItemByIndex')
   !< `ImGuiListClipper::IncludeItemByIndex`.
   import :: c_int, c_ptr
   implicit none
   type(c_ptr),    value :: self       !< Clipper.
   integer(c_int), value :: item_index !< Item.
   endsubroutine ImGuiListClipper_IncludeItemByIndex

   function ImGuiListClipper_Step(self) result(res) bind(C, name='ImGuiListClipper_Step')
   !< `ImGuiListClipper::Step`.
   import :: c_bool, c_ptr
   implicit none
   type(c_ptr), value :: self !< Clipper.
   logical(c_bool)    :: res  !< A range.
   endfunction ImGuiListClipper_Step
endinterface


interface
   function igTableFindByID(id) result(res) bind(C, name='igTableFindByID')
   !< `ImGui::TableFindByID(id)` (imgui_internal.h).
   import :: c_int, c_ptr
   implicit none
   integer(c_int), value :: id  !< Table ID.
   type(c_ptr)           :: res !< `ImGuiTable*`.
   endfunction igTableFindByID

   subroutine ImDrawList_AddText_Vec2(self, pos, col, text_begin, text_end) bind(C, name='ImDrawList_AddText_Vec2')
   !< `ImDrawList::AddText(pos, col, text_begin, text_end)`.
   import :: c_char, c_int, c_ptr, im_vec2
   implicit none
   type(c_ptr),            value      :: self          !< List.
   type(im_vec2),          value      :: pos           !< Position.
   integer(c_int),         value      :: col           !< Colour.
   character(kind=c_char), intent(in) :: text_begin(*) !< Text.
   type(c_ptr),            value      :: text_end      !< Its end (null: zero-terminated).
   endsubroutine ImDrawList_AddText_Vec2

   subroutine ImGuiIO_AddKeyEvent(self, key, down) bind(C, name='ImGuiIO_AddKeyEvent')
   !< ImGuiIO::AddKeyEvent, imgui.h.
   import :: c_bool, c_int, c_ptr
   implicit none
   type(c_ptr),     value :: self !< C `ImGuiIO*`.
   integer(c_int),  value :: key  !< C `ImGuiKey`.
   logical(c_bool), value :: down !< C `bool`.
   endsubroutine ImGuiIO_AddKeyEvent
endinterface

type, bind(C) :: dear_span
   !< `ImSpan<T>`: data, data end.
   type(c_ptr) :: data     !< Data.
   type(c_ptr) :: data_end !< Data end.
endtype dear_span

type, bind(C) :: dear_sort_specs
   !< `ImGuiTableSortSpecs`.
   type(c_ptr)     :: specs       !< Specs.
   integer(c_int)  :: specs_count !< SpecsCount.
   logical(c_bool) :: specs_dirty !< SpecsDirty.
endtype dear_sort_specs

integer(int32), parameter :: W = 800_int32           !< Display width [pixels].
integer(int32), parameter :: H = 600_int32           !< Display height [pixels].
integer(int32), parameter :: NF = 240_int32          !< Frames.
integer(int32), parameter :: F_INI = 150_int32       !< Frame of the first ini check.
integer(int32), parameter :: F_LOAD = 200_int32      !< Frame both sides load an ini text.
integer(int32), parameter :: MAXREC = 512_int32      !< Item rects recorded.
integer(int32), parameter :: MAXPAIR = 1024_int32    !< Texture rectangle pairs.
integer(int32), parameter :: MAXLIST = 64_int32      !< Lists of a frame.
integer(int32), parameter :: NFILES = 40_int32       !< The files' entries.
integer(int32), parameter :: NSCROLL = 30_int32      !< The scrolling table's rows.
integer(int32), parameter :: NT = 7_int32            !< Tables: files, 4 policies, api, scroll.
real(c_float),  parameter :: TOL = 1.0e-3_c_float    !< Texel tolerance of the mapped texture coordinates.
integer(int32), parameter :: PIX_THRESHOLD = 2_int32 !< A pixel differs when a channel differs by more.
integer(int32), parameter :: OI_DISPLAY = 8_int32, OI_DT = 24_int32, OI_WANT_TEXT = 202_int32 !< ImGuiIO offsets.
integer(int32), parameter :: OI_RESIZE_EDGES = 101_int32, OI_MOVE_TITLE = 102_int32, OI_BY_PAGE = 104_int32 !< ...
integer(int32), parameter :: IO_SIZE = 3080_int32    !< sizeof(ImGuiIO).
integer(int32), parameter :: TABLE_SIZE = 600_int32  !< sizeof(ImGuiTable).
integer(int32), parameter :: COLUMN_SIZE = 120_int32 !< sizeof(ImGuiTableColumn).
character(len=*), parameter :: GLYPHS = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 .,;:!?''"#%&()*+-/<=>[]_' &
                                        //'{|}~@$^' !< The characters the UI uses, loaded before the frames.
character(len=*), parameter :: TNAME(NT) = [character(len=12) :: '##entries', '##pol1', '##pol2', '##pol3', '##pol4', &
                                            '##api', '##scroll'] !< Tables' ID labels.
! ImGuiTable's fields compared (imgui_internal.h 1.93, offsetof on this ABI): floats, ints, shorts, bools
integer(int32), parameter :: TF32(49) = [124, 128, 172, 176, 188, 192, 196, 200, 204, 212, 216, 220, 224, 232, &
                                         244, 248, 252, 256, 260, 264, 268, 272, 276, 280, 284, 288, 292, 296, 300, 304, &
                                         308, 312, 316, 320, 324, 328, 332, 336, 340, 344, 348, 352, 356, 360, 364, 368, &
                                         436, 440, 444] !< Float fields.
integer(int32), parameter :: TI32(6) = [4, 108, 112, 116, 152, 448] !< Int fields.
integer(int32), parameter :: TI16(24) = [516, 518, 520, 522, 526, 528, 530, 532, 534, 536, 538, 542, 544, 546, 548, 550, &
                                         552, 556, 558, 560, 562, 566, 568, 570] !< Short fields.
integer(int32), parameter :: TBOOL(6) = [573, 579, 589, 584, 585, 580] !< Bool fields.
integer(int32), parameter :: CF32(19) = [4, 8, 12, 16, 20, 24, 28, 32, 36, 40, 44, 48, 60, 64, 68, 72, 76, 80, 84] !< ...
integer(int32), parameter :: CI32(3) = [0, 52, 56] !< Column int fields.
integer(int32), parameter :: CI16(8) = [90, 92, 94, 96, 98, 100, 102, 104] !< Column short fields.
integer(int32), parameter :: CBYTE(10) = [106, 107, 108, 109, 110, 111, 112, 114, 115, 116] !< Column byte fields.

type(app_object)           :: app               !< Application.
type(ui_context), target   :: ctx               !< B's context.
type(render_frame)         :: bframe            !< B's frame.
type(render_frame)         :: dframe            !< Dear ImGui's frame.
type(cpu_renderer)         :: cpu               !< The CPU renderer.
type(im_texture_ref)       :: tref              !< A user texture's reference (none here).
integer(int32)             :: owners(MAXLIST)   !< B's lists' windows.
type(c_ptr)                :: io_ptr            !< Dear ImGui's IO.
integer(c_int8_t), pointer :: io_raw(:)         !< IO bytes.
type(c_ptr)                :: dfont             !< Dear ImGui's font.
logical                    :: armed = .false.   !< The hook compares this frame.
integer(int32)             :: nfail = 0_int32   !< Failures.
integer(int32)             :: nprint = 0_int32  !< Failures printed.
integer(int32)             :: nframes = 0_int32 !< Frames compared.
integer(int32)             :: frame_now = 0_int32 !< The frame being built.
integer(int64)             :: nlists = 0_int64  !< Lists compared.
integer(int64)             :: ncmds = 0_int64   !< Commands compared.
integer(int64)             :: nvtx = 0_int64    !< Vertices compared.
integer(int64)             :: nidx = 0_int64    !< Indices compared.
integer(int64)             :: nglyphv = 0_int64 !< Vertices mapped through a glyph's rectangle.
integer(int64)             :: nuserv = 0_int64  !< Vertices of a user texture (none here).
integer(int64)             :: npix_bad = 0_int64 !< Pixels over the threshold, all frames.
integer(int64)             :: npix_diff = 0_int64 !< Pixels differing at all, all frames.
integer(int32)             :: max_pix = 0_int32 !< Largest channel difference.
real(c_float)              :: max_tex = 0.0_c_float !< Largest texel difference.
character(len=64)          :: rec_label(MAXREC) !< Items recorded: labels.
real(c_float)              :: rec_rect(4, MAXREC) !< Items recorded: rects (B's).
integer(int32)             :: nrec = 0_int32    !< Items recorded.
integer(int32)             :: npairs = 0_int32  !< Texture rectangle pairs.
real(c_float)              :: pd(4, MAXPAIR)    !< Dear ImGui's rectangles [texels].
real(c_float)              :: pb(4, MAXPAIR)    !< B's rectangles [texels].
integer(int32)             :: pk(MAXPAIR)       !< Their kind (0: special, else the glyph's code point).
real(c_float)              :: dtw, dth          !< Dear ImGui's texture size.
integer(int64)             :: nitems = 0_int64  !< Items whose rects were compared.
integer(int64)             :: ntables = 0_int64 !< Tables compared (after EndTable).
integer(int64)             :: nfields = 0_int64 !< Table and column fields compared.
integer(int64)             :: ncells = 0_int64  !< Cells begun (NextColumn, SetColumnIndex results compared).
integer(int32)             :: nsort = 0_int32   !< Sort specs compared.
integer(int32)             :: nsort_dirty = 0_int32 !< Sort specs found dirty (both agreeing).
integer(int32)             :: nclip_steps = 0_int32 !< Clipper steps compared.
integer(int32)             :: nhovered = 0_int32 !< Frames a table column was hovered (both agreeing).
integer(int32)             :: nresized = 0_int32 !< Frames a column was being resized (both agreeing).
integer(int32)             :: nreorder = 0_int32 !< Frames a column was being reordered (both agreeing).
integer(int32)             :: nfrozen = 0_int32  !< Frames a table had frozen rows and columns in effect.
integer(int32)             :: nini = 0_int32     !< `[Table]` sections compared.
integer(int32)             :: npicked = 0_int32  !< Rows picked (both agreeing).
integer(int32)             :: ndouble = 0_int32  !< Rows double-clicked (both agreeing).
integer(int32)             :: tb_handle(NT) = 0_int32 !< B's tables.
integer(c_int)             :: dear_id(NT) = 0_c_int   !< Dear ImGui's tables' IDs.
integer(int32)             :: sorted_log(64) = 0_int32 !< The files' sort keys asked (user ID * 2 + descending).
integer(int32)             :: nsorted = 0_int32  !< Keys logged.
integer(int32)             :: api_sorted_log(32) = 0_int32 !< The api table's sort specs when dirty (see check_sort).
integer(int32)             :: napi_sorted = 0_int32 !< Specs logged.
integer(int32)             :: nmenu = 0_int32    !< Frames a table's context menu was open (both agreeing).
integer(int32)             :: npatch = 0_int32   !< Stretched columns weighted 1 by FIGURE's patch for #11 (frame 1).
! the program's variables (Dear ImGui's: `_g`, B's: `_b`)
character(len=16)          :: fname(NFILES)     !< Files' names.
integer(int32)             :: fsize(NFILES)     !< Their sizes.
integer(int32)             :: fdate(NFILES)     !< Their dates.
logical                    :: ffolder(NFILES)   !< Folders.
integer(int32)             :: shown_g(NFILES), shown_b(NFILES) !< The files in their shown order (1-based).
integer(int32)             :: sel_g = 0_int32, sel_b = 0_int32 !< The file selected (0: none).

contains
   subroutine run()
   !< The test.
   integer(int32) :: f, s !< Frame, status.
   logical        :: ok   !< Passed.

   call app%init_headless(W, H)
   do f = 1_int32, 3_int32
      if (.not. app%next_frame()) error stop 'figure_test_ui_table: next_frame returned false headless'
   enddo
   io_ptr = igGetIO_Nil()
   call c_f_pointer(io_ptr, io_raw, [IO_SIZE])
   call setup()
   call make_files()
   s = int(fig_set_frame_hook(c_funloc(hook)), int32)
   do f = 1_int32, NF
      call inject(f)
      if (f > 1_int32) then
         call ui_end_frame(ctx)
         call ui_render(ctx, bframe, owners)
         bframe%texture_of => b_texture_of
         armed = .true.
      endif
      if (.not. app%next_frame()) error stop 'figure_test_ui_table: next_frame returned false headless'
      armed = .false.
      call ui_new_frame(ctx, rd_f32(io_raw, OI_DT), rd_bool(io_raw, OI_WANT_TEXT))
      frame_now = f
      if (f == F_LOAD) call load_ini()
      call script(f)
      if (f == F_INI .or. f == NF) call check_ini()
   enddo
   call ui_end_frame(ctx)
   call ui_render(ctx, bframe, owners)
   bframe%texture_of => b_texture_of
   armed = .true.
   if (.not. app%next_frame()) error stop 'figure_test_ui_table: next_frame returned false headless'
   armed = .false.
   call check_figure_ini()
   s = int(fig_set_frame_hook(c_null_funptr), int32)
   call app%destroy()
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_table: frames compared ', nframes, &
      ', lists ', nlists, ', commands ', ncmds, ', vertices ', nvtx, ' (glyphs ', nglyphv, '), indices ', nidx
   write(output_unit, '(A,ES10.3,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_table: largest texel difference ', max_tex, &
      ', pixels differing ', npix_diff, ', over ', PIX_THRESHOLD, ': ', npix_bad, ', largest channel difference ', max_pix
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_table: tables compared ', ntables, &
      ', fields ', nfields, ', cells ', ncells, ', items ', nitems, ', sort specs ', nsort, ' (dirty ', nsort_dirty
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_table: clipper steps ', nclip_steps, &
      ', frames hovered ', nhovered, ', resizing ', nresized, ', reordering ', nreorder, ', frozen ', nfrozen, &
      ', [Table] sections ', nini, ', rows picked ', npicked, ', double-clicked ', ndouble
   write(output_unit, '(A,64(1X,I0))') 'figure_test_ui_table: files sorted by', sorted_log(1:nsorted)
   write(output_unit, '(A,32(1X,I0))') 'figure_test_ui_table: api sort specs', api_sorted_log(1:napi_sorted)
   write(output_unit, '(A,I0)') 'figure_test_ui_table: frames with a context menu open ', nmenu
   write(output_unit, '(A,I0)') 'figure_test_ui_table: columns weighted 1 by the patch for #11 (ocornut/imgui#8718) ', &
      npatch
   ok = nfail == 0_int32 .and. nframes >= NF - 2_int32 .and. npix_bad == 0_int64 .and. nglyphv > 0_int64 .and. &
        ntables >= int(NT, int64) * int(NF - 2_int32, int64) .and. nresized > 10_int32 .and. nreorder > 2_int32 .and. &
        nfrozen > 20_int32 .and. nini >= 10_int32 .and. nclip_steps > 100_int32 .and. npicked >= 1_int32 .and. &
        ndouble >= 1_int32 .and. nsort_dirty >= 6_int32 .and. npatch == 3_int32 .and. nmenu >= 5_int32
   write(output_unit, '(A,I0)') 'figure_test_ui_table: failures ', nfail
   write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
   if (.not. ok) error stop 1
   endsubroutine run

   subroutine make_files()
   !< The files' entries, and both sides' order (the declaration's).
   integer(int32) :: i !< Counter.

   do i = 1_int32, NFILES
      ffolder(i) = mod(i, 5_int32) == 1_int32
      if (ffolder(i)) then
         write(fname(i), '(A,I2.2)') 'folder_', i
      else
         write(fname(i), '(A,I2.2,A)') 'file_', mod(i * 17_int32, NFILES), '.txt'
      endif
      fsize(i) = mod(i * 7919_int32, 9973_int32)
      fdate(i) = 20261100_int32 + mod(i * 13_int32, 30_int32) + 1_int32
      shown_g(i) = i
      shown_b(i) = i
   enddo
   endsubroutine make_files

   subroutine sort_files(shown, column, descending)
   !< The files' shown order sorted by a column (0 name, 1 size, 2 date), ascending or not (an insertion sort: stable).
   integer(int32), intent(inout) :: shown(:)   !< Order.
   integer(int32), intent(in)    :: column     !< Key column (its user ID).
   logical,        intent(in)    :: descending !< Largest first.
   integer(int32)                :: i, j, k    !< Counters.

   do i = 2_int32, NFILES
      k = shown(i)
      j = i - 1_int32
      do while (j >= 1_int32)
         if (.not. before(k, shown(j))) exit
         shown(j + 1_int32) = shown(j)
         j = j - 1_int32
      enddo
      shown(j + 1_int32) = k
   enddo

   contains
      function before(a, b) result(yes)
      !< File a sorts before file b.
      integer(int32), intent(in) :: a, b !< Files.
      logical                    :: yes  !< a first.

      select case (column)
      case (1_int32)
         yes = merge(fsize(a) > fsize(b), fsize(a) < fsize(b), descending)
      case (2_int32)
         yes = merge(fdate(a) > fdate(b), fdate(a) < fdate(b), descending)
      case default
         yes = merge(lgt(fname(a), fname(b)), llt(fname(a), fname(b)), descending)
      endselect
      endfunction before
   endsubroutine sort_files

   ! the script's events

   subroutine inject(f)
   !< The events queued before frame `f`: the mouse placed, then its button, the wheel and Shift.
   integer(int32), intent(in) :: f !< Frame.

   select case (f)
   case (5)                           ! the files sorted by size (twice: ascending, descending), then by name
      call aim_header(1_int32, 1_int32)
   case (12)
      call aim_header(1_int32, 0_int32)
   case (17)                          ! a fixed column of the first policy table resized by its border
      call aim_border(2_int32, 0_int32)
   case (19)
      call move_by(10.0_c_float, 0.0_c_float)
   case (20, 21, 22)
      call move_by(8.0_c_float, 0.0_c_float)
   case (28)                          ! the second policy table: a border double-clicked (auto-fit)
      call aim_border(3_int32, 1_int32)
   case (39)                          ! the stretched policy table: a border dragged left
      call aim_border(4_int32, 0_int32)
   case (42, 43, 44)
      call move_by(-7.0_c_float, 0.0_c_float)
   case (60)                          ! the api table: the first header dragged right past the second
      call aim_header(6_int32, 0_int32)
   case (64, 65, 66, 67)
      call move_by(30.0_c_float, 0.0_c_float)
   case (72)                          ! sorted by Unit, Shift + Key (a second key), Key (descending), Key (none)
      call aim_header(6_int32, 2_int32)
   case (77)
      call aim_header(6_int32, 0_int32)
   case (92)                          ! the scrolling table scrolled down and right
      call e_pos(200.0_c_float, 480.0_c_float)
   case (100)                         ! a border resized while scrolled
      call aim_border(7_int32, 2_int32)
   case (102, 103, 104)
      call move_by(9.0_c_float, 0.0_c_float)
   case (106)                         ! a header dragged left
      call aim_header(7_int32, 3_int32)
   case (108)
      call move_by(-40.0_c_float, 0.0_c_float)
   case (109)
      call move_by(-10.0_c_float, 0.0_c_float)
   case (115)                         ! the files: a row picked, another double-clicked
      call aim_row(3_int32)
   case (119)
      call aim_row(6_int32)
   case (126)                         ! the files scrolled under their frozen header
      call e_pos(150.0_c_float, 150.0_c_float)
   case (132)                         ! hovering: the api table's columns, a policy table's header
      call aim_header(6_int32, 1_int32)
   case (134)
      call e_pos(560.0_c_float, 460.0_c_float)
   case (136)
      call aim_header(5_int32, 2_int32)
   case (140)
      call e_pos(700.0_c_float, 160.0_c_float)
   case (160)                         ! a stretched column of the api table resized (its neighbour follows)
      call aim_border(6_int32, 0_int32)
   case (162, 163, 164)
      call move_by(-6.0_c_float, 0.0_c_float)
   case (170, 220)
      call e_pos(5.0_c_float, 595.0_c_float)
   case (180)                         ! the api table's context menu: opened on a header, an item hovered, a
      call aim_header(6_int32, 2_int32) ! column's visibility toggled, closed by a click outside
   case (185)
      call aim_menu(1_int32)
   case (188)
      call aim_menu(-3_int32)
   case (193)
      call e_pos(700.0_c_float, 560.0_c_float)
   case (210)                         ! after the settings are loaded: the first policy table resized again
      call aim_border(2_int32, 1_int32)
   case (212, 213)
      call move_by(6.0_c_float, 0.0_c_float)
   endselect
   select case (f)
   case (6, 9, 13, 18, 30, 32, 41, 63, 73, 79, 83, 87, 101, 107, 116, 120, 122, 161, 211)
      call e_btn2(0_int32, .true.)
   case (7, 10, 14, 23, 31, 33, 46, 68, 74, 80, 84, 88, 105, 110, 117, 121, 123, 165, 214)
      call e_btn2(0_int32, .false.)
   case (93)
      call e_wheel(0.0_c_float, -2.0_c_float)
   case (96)
      call e_wheel(-1.0_c_float, 0.0_c_float)
   case (127, 128)
      call e_wheel(0.0_c_float, -1.0_c_float)
   endselect
   if (f == 181_int32) call e_btn2(1_int32, .true.)
   if (f == 182_int32) call e_btn2(1_int32, .false.)
   if (f == 189_int32 .or. f == 194_int32) call e_btn2(0_int32, .true.)
   if (f == 190_int32 .or. f == 195_int32) call e_btn2(0_int32, .false.)
   if (f == 78_int32) call e_shift(.true.)
   if (f == 81_int32) call e_shift(.false.)
   endsubroutine inject

   subroutine aim_header(k, c)
   !< The mouse over the middle of a column's header (B's table `k`, column `c`, as laid out last frame).
   integer(int32), intent(in) :: k !< Table.
   integer(int32), intent(in) :: c !< Column (0-based).
   integer(int32)             :: t !< B's table.

   t = tb_handle(k)
   if (t == 0_int32) call fail('the script aims at a table never begun: ' // trim(TNAME(k)))
   if (t == 0_int32) return
   associate(tb => ctx%tables(t))
   call e_pos(im_trunc(0.5_c_float * (tb%columns(c)%min_x + tb%columns(c)%max_x)), &
              tb%outer_rect(2) + 0.5_c_float * ctx%font_size + 2.0_c_float)
   endassociate
   endsubroutine aim_header

   subroutine aim_border(k, c)
   !< The mouse on a column's right border, in its header row.
   integer(int32), intent(in) :: k !< Table.
   integer(int32), intent(in) :: c !< Column (0-based).
   integer(int32)             :: t !< B's table.

   t = tb_handle(k)
   if (t == 0_int32) call fail('the script aims at a table never begun: ' // trim(TNAME(k)))
   if (t == 0_int32) return
   associate(tb => ctx%tables(t))
   call e_pos(tb%columns(c)%max_x, tb%outer_rect(2) + 0.5_c_float * ctx%font_size + 2.0_c_float)
   endassociate
   endsubroutine aim_border

   subroutine aim_row(i)
   !< The mouse over a shown row of the files' table (1-based, as last laid out): the first from it not disabled.
   integer(int32), intent(in) :: i !< Row.
   integer(int32)             :: r !< Row aimed.

   r = i
   do while (mod(shown_b(r), 9_int32) == 4_int32)
      r = r + 1_int32
   enddo
   call aim('row ' // itoa(r), 0.3_c_float, 0.5_c_float)
   endsubroutine aim_row

   subroutine aim(label, fx, fy)
   !< The mouse to a recorded item.
   character(len=*), intent(in) :: label !< Label.
   real(c_float),    intent(in) :: fx    !< Fraction of the width.
   real(c_float),    intent(in) :: fy    !< Fraction of the height.
   real(c_float)                :: r(4)  !< Rect.
   integer(int32)               :: i     !< Counter.

   r = 0.0_c_float
   do i = 1_int32, nrec
      if (rec_label(i) == label) r = rec_rect(:, i)
   enddo
   if (all(r == 0.0_c_float)) call fail('the script aims at an item never recorded: ' // label)
   call e_pos(r(1) + (r(3) - r(1)) * fx, r(2) + (r(4) - r(2)) * fy)
   endsubroutine aim

   subroutine aim_menu(k)
   !< The mouse over an item of the open popup (B's top one): `k` >= 0 the k-th of the first rows (sizing, reset),
   !< `k` < 0 the (-k)-th visibility item, after the separator.
   integer(int32), intent(in) :: k  !< Item.
   integer(int32)             :: w  !< Popup window.
   real(c_float)              :: y, line !< Ordinate, line height.

   if (ctx%n_open_popups < 1_int32) then
      call fail('frame ' // itoa(frame_now) // ': the script aims at a menu not open')
      return
   endif
   w = ctx%open_popups(ctx%n_open_popups)%window
   if (w == 0_int32) return
   line = ctx%font_size + ctx%style%item_spacing(2)
   y = ctx%windows(w)%pos(2) + ctx%windows(w)%window_padding(2) + 0.5_c_float * ctx%font_size
   if (k >= 0_int32) then
      y = y + real(k, c_float) * line
   else
      y = y + 3.0_c_float * line + 1.0_c_float + ctx%style%item_spacing(2) + real(-k - 1_int32, c_float) * line
   endif
   call e_pos(ctx%windows(w)%pos(1) + 20.0_c_float, y)
   endsubroutine aim_menu

   subroutine move_by(dx, dy)
   !< The mouse moved from where it is.
   real(c_float), intent(in) :: dx, dy !< Displacement [pixels].

   call e_pos(ctx%io%mouse_pos(1) + dx, ctx%io%mouse_pos(2) + dy)
   endsubroutine move_by

   subroutine e_shift(down)
   !< The Shift modifier to both.
   logical, intent(in) :: down !< Pressed.

   call ImGuiIO_AddKeyEvent(io_ptr, ImGuiMod_Shift, logical(down, c_bool))
   call io_add_key(ctx%io, int(ImGuiMod_Shift, int32), down)
   endsubroutine e_shift

   ! the UI

   subroutine script(f)
   !< The windows and tables of frame `f`, on both sides.
   integer(int32), intent(in) :: f  !< Frame.
   logical(c_bool)            :: vg !< Dear ImGui's Begin result.
   logical                    :: vb !< B's Begin result.
   integer(int32)             :: k  !< Policy table.

   call both_window('Files', 10.0_c_float, 10.0_c_float, 420.0_c_float, 300.0_c_float, vg, vb)
   if (vb) then
      call both_text('Entries')
      call both_files(200.0_c_float)
   endif
   call both_end()
   call both_window('Matrix', 440.0_c_float, 10.0_c_float, 350.0_c_float, 580.0_c_float, vg, vb)
   if (vb) then
      do k = 1_int32, 4_int32
         call both_policy(k)
      enddo
      call both_api(f)
   endif
   call both_end()
   call both_window('Scroll', 10.0_c_float, 320.0_c_float, 420.0_c_float, 270.0_c_float, vg, vb)
   if (vb) call both_scroll()
   call both_end()
   if (logical(igGetWindowDpiScale() /= ctx%current_dpi_scale)) call fail('the DPI scale differs')
   endsubroutine script

   subroutine both_window(name, x, y, sx, sy, vg, vb)
   !< `Begin` of a window placed and sized once.
   character(len=*), intent(in)  :: name   !< Name.
   real(c_float),    intent(in)  :: x, y   !< Position.
   real(c_float),    intent(in)  :: sx, sy !< Size.
   logical(c_bool),  intent(out) :: vg     !< Dear ImGui's result.
   logical,          intent(out) :: vb     !< B's result.

   call igSetNextWindowPos(im_vec2(x, y), ImGuiCond_FirstUseEver, im_vec2(0.0_c_float, 0.0_c_float))
   call ui_set_next_window_pos(ctx, x, y, ImGuiCond_FirstUseEver)
   call igSetNextWindowSize(im_vec2(sx, sy), ImGuiCond_FirstUseEver)
   call ui_set_next_window_size(ctx, sx, sy, ImGuiCond_FirstUseEver)
   vg = igBegin(name // c_null_char, c_null_ptr, int(ImGuiWindowFlags_NoDocking, c_int))
   vb = ui_begin(ctx, name, ImGuiWindowFlags_NoDocking)
   call check_l(name // ' Begin', logical(vg), vb)
   endsubroutine both_window

   subroutine both_end()
   !< `End` on both sides.

   call igEnd()
   call ui_end(ctx)
   endsubroutine both_end

   function both_begin_table(k, columns, flags, sx, sy) result(visible)
   !< `BeginTable` on both sides, the results compared, the tables' handles and IDs kept.
   integer(int32), intent(in) :: k       !< Table.
   integer(int32), intent(in) :: columns !< Columns.
   integer(int32), intent(in) :: flags   !< Flags.
   real(c_float),  intent(in) :: sx, sy  !< Outer size.
   logical                    :: visible !< Begun on both.
   logical                    :: vg, vb  !< Results.

   dear_id(k) = igGetID_Str(trim(TNAME(k)) // c_null_char)
   if (int(dear_id(k), int32) /= ui_get_id(ctx, trim(TNAME(k)))) call fail(trim(TNAME(k)) // ': the table''s ID differs')
   vg = logical(igBeginTable(trim(TNAME(k)) // c_null_char, int(columns, c_int), int(flags, c_int), im_vec2(sx, sy), &
                             0.0_c_float))
   vb = ui_begin_table(ctx, trim(TNAME(k)), columns, flags, sx, sy)
   call check_l(trim(TNAME(k)) // ' BeginTable', vg, vb)
   if (vb) tb_handle(k) = ui_current_table(ctx)
   visible = vg .and. vb
   if (vg .neqv. vb) error stop 'figure_test_ui_table: the tables diverged'
   endfunction both_begin_table

   subroutine both_end_table(k)
   !< `EndTable` on both sides, then the tables compared.
   integer(int32), intent(in) :: k !< Table.

   call igEndTable()
   call ui_end_table(ctx)
   call compare_table(k)
   call check_cursor(trim(TNAME(k)) // ' EndTable')
   endsubroutine both_end_table

   subroutine both_setup_column(label, flags, init, user)
   !< `TableSetupColumn` on both sides.
   character(len=*), intent(in) :: label !< Label.
   integer(int32),   intent(in) :: flags !< Flags.
   real(c_float),    intent(in) :: init  !< Width or weight.
   integer(int32),   intent(in) :: user  !< User ID.

   call igTableSetupColumn(label // c_null_char, int(flags, c_int), init, int(user, c_int))
   call ui_table_setup_column(ctx, label, flags, init, user)
   endsubroutine both_setup_column

   subroutine both_next_row(flags, min_height)
   !< `TableNextRow` on both sides.
   integer(int32), intent(in) :: flags      !< Row flags.
   real(c_float),  intent(in) :: min_height !< Minimum height.

   call igTableNextRow(int(flags, c_int), min_height)
   call ui_table_next_row(ctx, flags, min_height)
   call check_cursor('NextRow')
   endsubroutine both_next_row

   subroutine both_next_column(where)
   !< `TableNextColumn` on both sides, the results compared.
   character(len=*), intent(in) :: where !< Where.

   call check_l(where // ' NextColumn', logical(igTableNextColumn()), ui_table_next_column(ctx))
   ncells = ncells + 1_int64
   call check_cursor(where // ' NextColumn')
   endsubroutine both_next_column

   subroutine both_set_column(c, where)
   !< `TableSetColumnIndex` on both sides, the results compared.
   integer(int32),   intent(in) :: c     !< Column.
   character(len=*), intent(in) :: where !< Where.

   call check_l(where // ' SetColumnIndex', logical(igTableSetColumnIndex(int(c, c_int))), ui_table_set_column_index(ctx, c))
   ncells = ncells + 1_int64
   call check_cursor(where // ' SetColumnIndex')
   endsubroutine both_set_column

   subroutine both_headers_row(where)
   !< `TableHeadersRow` on both sides.
   character(len=*), intent(in) :: where !< Where.

   call igTableHeadersRow()
   call ui_table_headers_row(ctx)
   call check_cursor(where // ' HeadersRow')
   endsubroutine both_headers_row

   subroutine both_text(text)
   !< `TextUnformatted(text)`, its rect compared.
   character(len=*), intent(in) :: text !< Text.

   call igTextUnformatted(text // c_null_char, c_null_ptr)
   call ui_text(ctx, text)
   call item_rect(text)
   endsubroutine both_text

   subroutine both_text_disabled(text)
   !< `TextDisabled("%s", text)`: the text in the disabled colour.
   character(len=*), intent(in) :: text !< Text.

   call igPushStyleColor_U32(ImGuiCol_Text, igGetColorU32_Col(ImGuiCol_TextDisabled, 1.0_c_float))
   call igTextUnformatted(text // c_null_char, c_null_ptr)
   call igPopStyleColor(1_c_int)
   call ui_push_style_color(ctx, ImGuiCol_Text, ui_color_u32(ctx, ImGuiCol_TextDisabled))
   call ui_text(ctx, text)
   call ui_pop_style_color(ctx, 1_int32)
   call item_rect(text)
   endsubroutine both_text_disabled

   subroutine check_sort(k, where)
   !< `TableGetSortSpecs` on both sides: the specs compared, cleared when dirty; the files sorted (table 1).
   integer(int32),   intent(in) :: k     !< Table.
   character(len=*), intent(in) :: where !< Where.
   type(c_ptr)                  :: p     !< Dear ImGui's specs.
   type(dear_sort_specs), pointer :: ds  !< Its specs.
   integer(c_int8_t), pointer   :: raw(:) !< Its keys' bytes.
   integer(int32)               :: t, i, col, dir, uid !< Table, key, its fields.
   logical                      :: desc  !< Descending.

   p = igTableGetSortSpecs()
   t = ui_table_get_sort_specs(ctx)
   if (c_associated(p) .neqv. (t > 0_int32)) then
      call fail('frame ' // itoa(frame_now) // ' ' // where // ': sort specs present differ')
      return
   endif
   if (t == 0_int32) return
   nsort = nsort + 1_int32
   call c_f_pointer(p, ds)
   associate(tb => ctx%tables(t))
   if (int(ds%specs_count, int32) /= tb%specs_count .or. (logical(ds%specs_dirty) .neqv. tb%specs_dirty)) then
      call fail('frame ' // itoa(frame_now) // ' ' // where // ': sort specs count, dirty (Dear) ' // &
                itoa(int(ds%specs_count, int32)) // ' ' // merge('T', 'F', logical(ds%specs_dirty)) // ' (B) ' // &
                itoa(tb%specs_count) // ' ' // merge('T', 'F', tb%specs_dirty))
   endif
   if (ds%specs_count > 0_c_int) then
      call c_f_pointer(ds%specs, raw, [12_int32 * int(ds%specs_count, int32)])
      do i = 0_int32, min(int(ds%specs_count, int32), tb%specs_count) - 1_int32
         uid = rd_i32(raw, 12_int32 * i)
         col = rd_i16(raw, 12_int32 * i + 4_int32)
         dir = iand(int(raw(12_int32 * i + 9_int32), int32), 255_int32)
         if (uid /= tb%spec_user_id(i) .or. col /= tb%spec_column(i) .or. dir /= tb%spec_direction(i) .or. &
             rd_i16(raw, 12_int32 * i + 6_int32) /= tb%spec_order(i)) &
            call fail('frame ' // itoa(frame_now) // ' ' // where // ': sort key ' // itoa(i) // ' (Dear) ' // itoa(uid) // &
                      ' ' // itoa(col) // ' ' // itoa(dir) // ' (B) ' // itoa(tb%spec_user_id(i)) // ' ' // &
                      itoa(tb%spec_column(i)) // ' ' // itoa(tb%spec_direction(i)))
      enddo
   endif
   if (tb%specs_dirty) then
      nsort_dirty = nsort_dirty + 1_int32
      if (k == 6_int32 .and. napi_sorted < size(api_sorted_log)) then
         napi_sorted = napi_sorted + 1_int32 ! the api table's keys: count, then each key's column and direction
         api_sorted_log(napi_sorted) = 100_int32 * tb%specs_count
         do i = 0_int32, min(tb%specs_count, 2_int32) - 1_int32
            api_sorted_log(napi_sorted) = api_sorted_log(napi_sorted) + merge(10_int32, 1_int32, i == 0_int32) * &
                                          (2_int32 * tb%spec_column(i) + tb%spec_direction(i))
         enddo
      endif
      if (k == 1_int32 .and. tb%specs_count > 0_int32) then
         desc = tb%spec_direction(0) == 2_int32
         call sort_files(shown_b, tb%spec_user_id(0), desc)
         if (nsorted < size(sorted_log)) then
            nsorted = nsorted + 1_int32
            sorted_log(nsorted) = 2_int32 * tb%spec_user_id(0) + merge(1_int32, 0_int32, desc)
         endif
      endif
   endif
   if (logical(ds%specs_dirty) .and. k == 1_int32 .and. ds%specs_count > 0_c_int) then
      call c_f_pointer(ds%specs, raw, [12_int32])
      call sort_files(shown_g, rd_i32(raw, 0_int32), iand(int(raw(9), int32), 255_int32) == 2_int32)
   endif
   ds%specs_dirty = .false._c_bool
   tb%specs_dirty = .false.
   endassociate
   if (any(shown_g /= shown_b)) call fail('frame ' // itoa(frame_now) // ' the files'' order differs')
   endsubroutine check_sort

   ! the tables

   subroutine both_files(height)
   !< FIGURE's file dialog table (`draw_entries` of native/figure_files.cpp).
   real(c_float), intent(in)    :: height !< Height.
   type(ui_list_clipper)        :: clip   !< B's clipper.
   type(dear_clipper), pointer  :: dc     !< Dear ImGui's.
   type(c_ptr)                  :: cp     !< Its address.
   type(im_vec2)                :: atg    !< Dear ImGui's cursor.
   real(c_float)                :: atb(2) !< B's.
   real(c_float)                :: fs     !< Font size.
   logical                      :: sg, sb, hg, hb, off !< Steps, hits, a disabled row.
   integer(int32)               :: r, i, c, flags !< Row, entry, column, flags.
   integer(c_int32_t)           :: icol, tcol !< Colours.
   character(len=:), allocatable :: ng, nb !< Column names.

   fs = ctx%font_size
   flags = ior(ior(ior(ImGuiTableFlags_Sortable, ImGuiTableFlags_ScrollY), ior(ImGuiTableFlags_RowBg, &
               ImGuiTableFlags_BordersOuter)), ior(ImGuiTableFlags_Resizable, ImGuiTableFlags_SizingFixedFit))
   if (.not. both_begin_table(1_int32, 3_int32, flags, 0.0_c_float, height)) return
   call igTableSetupScrollFreeze(0_c_int, 1_c_int)
   call ui_table_setup_scroll_freeze(ctx, 0_int32, 1_int32)
   call both_setup_column('Name', ior(ImGuiTableColumnFlags_WidthStretch, ImGuiTableColumnFlags_DefaultSort), &
                          0.0_c_float, 0_int32)
   call both_setup_column('Size', ImGuiTableColumnFlags_WidthFixed, 5.5_c_float * fs, 1_int32)
   call both_setup_column('Modified', ImGuiTableColumnFlags_WidthFixed, 8.0_c_float * fs, 2_int32)
   call both_next_row(ImGuiTableRowFlags_Headers, 0.0_c_float)
   do c = 0_int32, 2_int32
      call both_set_column(c, 'files header')
      ng = cstr(igTableGetColumnName_Int(int(c, c_int)))
      nb = ui_table_get_column_name(ctx, c)
      if (ng /= nb) call fail('frame ' // itoa(frame_now) // ' a column''s name differs: ' // ng // ' ' // nb)
      call igTableHeader(ng // c_null_char)
      call ui_table_header(ctx, nb)
      call item_rect('files header ' // nb)
   enddo
   call check_sort(1_int32, 'files')
   icol = ui_color_u32(ctx, ImGuiCol_PlotLines)
   tcol = ui_color_u32(ctx, ImGuiCol_Text)
   cp = ImGuiListClipper_ImGuiListClipper()
   call c_f_pointer(cp, dc)
   call ImGuiListClipper_Begin(cp, int(NFILES, c_int), -1.0_c_float)
   call ui_clipper_begin(clip, ctx, NFILES)
   do
      sg = logical(ImGuiListClipper_Step(cp))
      sb = ui_clipper_step(clip, ctx)
      if (sg .neqv. sb .or. (sb .and. (dc%display_start /= clip%display_start .or. dc%display_end /= clip%display_end))) then
         call fail('frame ' // itoa(frame_now) // ' files: the clipper''s step differs (Dear) ' // &
                   itoa(int(dc%display_start, int32)) // ' ' // itoa(int(dc%display_end, int32)) // ' (B) ' // &
                   itoa(clip%display_start) // ' ' // itoa(clip%display_end))
         error stop 'figure_test_ui_table: the clippers diverged'
      endif
      if (.not. sb) exit
      nclip_steps = nclip_steps + 1_int32
      do r = clip%display_start, clip%display_end - 1_int32
         i = shown_b(r + 1_int32)
         off = mod(i, 9_int32) == 4_int32
         call both_next_row(0_int32, 0.0_c_float)
         call both_set_column(0_int32, 'files row')
         call igPushID_Int(int(r, c_int))
         call ui_push_id_int(ctx, r)
         if (off) then
            call igBeginDisabled(.true._c_bool)
            call ui_begin_disabled(ctx, .true.)
         endif
         atg = igGetCursorScreenPos()
         atb = ui_get_cursor_screen_pos(ctx)
         if (atg%x /= atb(1) .or. atg%y /= atb(2)) call fail('frame ' // itoa(frame_now) // ' files: the cursor differs')
         hg = logical(igSelectable_Bool('##entry' // c_null_char, logical(sel_g == shown_g(r + 1), c_bool), &
                                        int(ior(ImGuiSelectableFlags_SpanAllColumns, ImGuiSelectableFlags_AllowDoubleClick), &
                                            c_int), im_vec2(0.0_c_float, 0.0_c_float)))
         hb = ui_selectable(ctx, '##entry', sel_b == i, ior(ImGuiSelectableFlags_SpanAllColumns, &
                                                             ImGuiSelectableFlags_AllowDoubleClick))
         call check_l('files row ' // itoa(r + 1_int32), hg, hb)
         call item_rect('row ' // itoa(r + 1_int32))
         call ImDrawList_AddText_Vec2(igGetWindowDrawList(), atg, int(merge(icol, tcol, ffolder(i)), c_int), &
                                      merge('D', 'F', ffolder(i)) // c_null_char, c_null_ptr)
         call ui_add_text(ctx, atb(1), atb(2), merge(icol, tcol, ffolder(i)), merge('D', 'F', ffolder(i)))
         call ImDrawList_AddText_Vec2(igGetWindowDrawList(), im_vec2(atg%x + 1.6_c_float * fs, atg%y), &
                                      int(tcol, c_int), trim(fname(i)) // c_null_char, c_null_ptr)
         call ui_add_text(ctx, atb(1) + 1.6_c_float * fs, atb(2), tcol, trim(fname(i)))
         if (off) then
            call igEndDisabled()
            call ui_end_disabled(ctx)
         endif
         if (hg) sel_g = shown_g(r + 1)
         if (hb) then
            sel_b = i
            npicked = npicked + 1_int32
            if (logical(igIsMouseDoubleClicked_Nil(0_c_int)) .neqv. ui_is_mouse_double_clicked(ctx, 0_int32)) &
               call fail('frame ' // itoa(frame_now) // ' files: the double click differs')
            if (ui_is_mouse_double_clicked(ctx, 0_int32)) ndouble = ndouble + 1_int32
         endif
         call both_set_column(1_int32, 'files row')
         call both_text_disabled(itoa(fsize(i)) // ' B')
         call both_set_column(2_int32, 'files row')
         call both_text_disabled(itoa(fdate(i)))
         call igPopID()
         call ui_pop_id(ctx)
      enddo
   enddo
   call ImGuiListClipper_destroy(cp)
   call both_end_table(1_int32)
   endsubroutine both_files

   subroutine both_policy(k)
   !< A sizing policy's table: three columns declared without widths, a headers row, three rows of texts.
   integer(int32), intent(in) :: k     !< Policy (1 to 4).
   integer(int32)              :: flags, r, c !< Flags, row, column.
   character(len=*), parameter :: CELLS(9) = [character(len=14) :: 'x', 'wide text', 'mid', 'a longer one', 'b', &
                                              'cc', 'zz', 'quite wide', 'q'] !< The cells' texts.

   select case (k)
   case (1_int32)
      flags = ior(ImGuiTableFlags_SizingFixedFit, ImGuiTableFlags_NoHostExtendX)
   case (2_int32)
      flags = ImGuiTableFlags_SizingFixedSame
   case (3_int32)
      flags = ImGuiTableFlags_SizingStretchProp
   case default
      flags = ior(ior(ImGuiTableFlags_SizingStretchSame, ImGuiTableFlags_PadOuterX), ImGuiTableFlags_BordersInnerH)
   endselect
   flags = ior(flags, ior(ior(ImGuiTableFlags_BordersV, ImGuiTableFlags_BordersOuter), &
                          ior(ImGuiTableFlags_Resizable, ImGuiTableFlags_RowBg)))
   if (.not. both_begin_table(k + 1_int32, 3_int32, flags, 0.0_c_float, 0.0_c_float)) return
   call both_setup_column('A', 0_int32, 0.0_c_float, 0_int32)
   call both_setup_column('Bb', 0_int32, 0.0_c_float, 0_int32)
   call both_setup_column('Ccc', 0_int32, 0.0_c_float, 0_int32)
   call both_headers_row(trim(TNAME(k + 1_int32)))
   do r = 1_int32, 3_int32
      do c = 1_int32, 3_int32
         call both_next_column(trim(TNAME(k + 1_int32)))
         call both_text(trim(CELLS(mod(3_int32 * (r - 1_int32) + c + k, 9_int32) + 1_int32)))
      enddo
   enddo
   call both_end_table(k + 1_int32)
   if (k == 3_int32 .and. frame_now == 1_int32) then ! SizingStretchProp's first frame: every auto width is 0
      do c = 0_int32, 2_int32
         if (transfer(ctx%tables(tb_handle(4))%columns(c)%stretch_weight, 0_int32) == transfer(1.0_c_float, 0_int32)) &
            npatch = npatch + 1_int32
      enddo
   endif
   endsubroutine both_policy

   subroutine both_api(f)
   !< The table `ig_begin_table` builds: borders, row background, resizable, sortable (several keys, tristate),
   !< hideable, reorderable, the hovered column highlighted; row and cell colours; columns hidden and shown.
   integer(int32), intent(in) :: f !< Frame.
   integer(int32)             :: flags, r, c, hg, hb !< Flags, row, column, hovered columns.
   integer(c_int32_t)         :: col !< A colour.
   character(len=*), parameter :: ROWS(4, 5) = reshape([character(len=10) :: &
      'alfa', '1.5', 'm', 'first', 'beta', '22.25', 'km', 'second', 'gamma', '0.125', 's', 'iii', &
      'delta', '7', 'kg', 'iv', 'epsilon', '31.0', 'N', 'v'], [4, 5]) !< Cells (no lowercase `h`).

   flags = ior(ior(ior(ImGuiTableFlags_Borders, ImGuiTableFlags_RowBg), ior(ImGuiTableFlags_Resizable, &
               ImGuiTableFlags_Sortable)), ior(ior(ImGuiTableFlags_Hideable, ImGuiTableFlags_Reorderable), &
               ior(ior(ImGuiTableFlags_SortMulti, ImGuiTableFlags_SortTristate), ImGuiTableFlags_HighlightHoveredColumn)))
   if (.not. both_begin_table(6_int32, 4_int32, flags, 0.0_c_float, 0.0_c_float)) return
   call both_setup_column('Key', ImGuiTableColumnFlags_WidthStretch, 1.0_c_float, 10_int32)
   call both_setup_column('Value', ior(ImGuiTableColumnFlags_WidthStretch, ImGuiTableColumnFlags_PreferSortDescending), &
                          2.0_c_float, 11_int32)
   call both_setup_column('Unit', ior(ImGuiTableColumnFlags_WidthFixed, ImGuiTableColumnFlags_NoHide), 40.0_c_float, &
                          12_int32)
   call both_setup_column('Note', ior(ImGuiTableColumnFlags_WidthStretch, ImGuiTableColumnFlags_DefaultHide), &
                          1.0_c_float, 13_int32)
   if (f == 124_int32 .or. f == 176_int32) call both_enable(1_int32, .false.)
   if (f == 140_int32) call both_enable(3_int32, .true.)
   if (f == 150_int32) call both_enable(1_int32, .true.)
   call both_headers_row('api')
   do c = 0_int32, 3_int32
      call check_i('api header flags ' // itoa(c), int(igTableGetColumnFlags(int(c, c_int)), int32), &
                   ui_table_get_column_flags(ctx, c))
   enddo
   call check_i('api column flags past the last', int(igTableGetColumnFlags(4_c_int), int32), &
                ui_table_get_column_flags(ctx, 4_int32))
   call check_sort(6_int32, 'api')
   do r = 1_int32, 5_int32
      call both_next_row(0_int32, 0.0_c_float)
      if (r == 2_int32) then
         col = ui_color_u32(ctx, ImGuiCol_CheckMark, 0.35_c_float)
         call igTableSetBgColor(ImGuiTableBgTarget_RowBg1, int(col, c_int), -1_c_int)
         call ui_table_set_bg_color(ctx, ImGuiTableBgTarget_RowBg1, col)
      endif
      do c = 1_int32, 4_int32
         call both_next_column('api')
         if (r == 4_int32 .and. c == 2_int32) then
            col = ui_color_u32(ctx, ImGuiCol_PlotLines, 0.5_c_float)
            call igTableSetBgColor(ImGuiTableBgTarget_CellBg, int(col, c_int), 1_c_int)
            call ui_table_set_bg_color(ctx, ImGuiTableBgTarget_CellBg, col, 1_int32)
         endif
         call both_text(trim(ROWS(c, r)))
      enddo
   enddo
   hg = int(igTableGetHoveredColumn(), int32)
   hb = ui_table_get_hovered_column(ctx)
   call check_i('api hovered column', hg, hb)
   if (hb >= 0_int32) nhovered = nhovered + 1_int32
   call both_end_table(6_int32)
   endsubroutine both_api

   subroutine both_enable(c, enabled)
   !< `TableSetColumnEnabled` on both sides.
   integer(int32), intent(in) :: c       !< Column.
   logical,        intent(in) :: enabled !< Shown.

   call igTableSetColumnEnabled(int(c, c_int), logical(enabled, c_bool))
   call ui_table_set_column_enabled(ctx, c, enabled)
   endsubroutine both_enable

   subroutine both_scroll()
   !< A table scrolling on both axes, a column and a row frozen, its rows through a list clipper.
   type(ui_list_clipper)        :: clip   !< B's clipper.
   type(dear_clipper), pointer  :: dc     !< Dear ImGui's.
   type(c_ptr)                  :: cp     !< Its address.
   integer(int32)               :: flags, r, c !< Flags, row, column.
   logical                      :: sg, sb !< Steps.

   flags = ior(ior(ior(ImGuiTableFlags_ScrollX, ImGuiTableFlags_ScrollY), ior(ImGuiTableFlags_Borders, &
               ImGuiTableFlags_RowBg)), ior(ior(ImGuiTableFlags_Resizable, ImGuiTableFlags_Reorderable), &
               ImGuiTableFlags_SizingFixedFit))
   if (.not. both_begin_table(7_int32, 8_int32, flags, 0.0_c_float, 0.0_c_float)) return
   call igTableSetupScrollFreeze(1_c_int, 1_c_int)
   call ui_table_setup_scroll_freeze(ctx, 1_int32, 1_int32)
   do c = 0_int32, 7_int32
      call both_setup_column('C' // itoa(c), ImGuiTableColumnFlags_WidthFixed, 70.0_c_float, 0_int32)
   enddo
   call both_headers_row('scroll')
   cp = ImGuiListClipper_ImGuiListClipper()
   call c_f_pointer(cp, dc)
   call ImGuiListClipper_Begin(cp, int(NSCROLL, c_int), -1.0_c_float)
   call ui_clipper_begin(clip, ctx, NSCROLL)
   do
      sg = logical(ImGuiListClipper_Step(cp))
      sb = ui_clipper_step(clip, ctx)
      if (sg .neqv. sb .or. (sb .and. (dc%display_start /= clip%display_start .or. dc%display_end /= clip%display_end))) then
         call fail('frame ' // itoa(frame_now) // ' scroll: the clipper''s step differs (Dear) ' // &
                   itoa(int(dc%display_start, int32)) // ' ' // itoa(int(dc%display_end, int32)) // ' (B) ' // &
                   itoa(clip%display_start) // ' ' // itoa(clip%display_end))
         error stop 'figure_test_ui_table: the clippers diverged'
      endif
      if (.not. sb) exit
      nclip_steps = nclip_steps + 1_int32
      do r = clip%display_start, clip%display_end - 1_int32
         call both_next_row(0_int32, 0.0_c_float)
         do c = 0_int32, 7_int32
            call both_next_column('scroll')
            call both_text('R' // itoa(r) // ' c' // itoa(c)) ! (a lowercase r lies at x = 0 of Dear ImGui's atlas here)
         enddo
      enddo
   enddo
   call ImGuiListClipper_destroy(cp)
   associate(tb => ctx%tables(tb_handle(7)))
   if (tb%freeze_rows_count > 0_int32 .and. tb%freeze_columns_count > 0_int32) nfrozen = nfrozen + 1_int32
   endassociate
   call both_end_table(7_int32)
   endsubroutine both_scroll

   ! the tables' data compared

   subroutine compare_table(k)
   !< Dear ImGui's table (its `ImGuiTable` and columns, read at their offsets) against B's, after EndTable.
   integer(int32), intent(in) :: k !< Table.
   type(c_ptr)                :: p !< Dear ImGui's table.
   integer(c_int8_t), pointer :: raw(:), craw(:) !< Its bytes, its columns' bytes.
   type(dear_span), pointer   :: span  !< Its columns.
   integer(int32)             :: t, i, c, n, off, bv, dv !< Table, counters, values.
   real(c_float)              :: bf, df !< Values.
   character(len=48)          :: what   !< Field.

   p = igTableFindByID(dear_id(k))
   t = tb_handle(k)
   if (.not. c_associated(p) .or. t == 0_int32) then
      call fail('frame ' // itoa(frame_now) // ' ' // trim(TNAME(k)) // ': a table is missing')
      return
   endif
   ntables = ntables + 1_int64
   call c_f_pointer(p, raw, [TABLE_SIZE])
   associate(tb => ctx%tables(t))
   do i = 1_int32, size(TF32, kind=int32)
      off = TF32(i)
      df = rd_f32(raw, off)
      bf = table_f32(tb, off)
      call cmp_f(df, bf, 'table f32 @' // itoa(off))
   enddo
   do i = 1_int32, size(TI32, kind=int32)
      off = TI32(i)
      call cmp_i(rd_i32(raw, off), table_i32(tb, off), 'table i32 @' // itoa(off))
   enddo
   do i = 1_int32, size(TI16, kind=int32)
      off = TI16(i)
      call cmp_i(rd_i16(raw, off), table_i16(tb, off), 'table i16 @' // itoa(off))
   enddo
   do i = 1_int32, size(TBOOL, kind=int32)
      off = TBOOL(i)
      call cmp_i(int(raw(off + 1), int32), merge(1_int32, 0_int32, table_bool(tb, off)), 'table bool @' // itoa(off))
   enddo
   if (tb%resized_column >= 0_int32) nresized = nresized + 1_int32
   if (tb%is_context_popup_open) nmenu = nmenu + 1_int32
   if (tb%reorder_column >= 0_int32 .and. ctx%active_id /= 0_int32) nreorder = nreorder + 1_int32
   call c_f_pointer(transfer(transfer(p, 0_c_intptr_t) + 24_c_intptr_t, p), span)
   n = int(rd_i32(raw, 108_int32), int32)
   if (n /= tb%columns_count) return
   call c_f_pointer(span%data, craw, [COLUMN_SIZE * n])
   do c = 0_int32, n - 1_int32
      associate(col => tb%columns(c))
      do i = 1_int32, size(CF32, kind=int32)
         off = CF32(i)
         write(what, '(A,I0,A,I0)') 'column ', c, ' f32 @', off
         call cmp_f(rd_f32(craw, COLUMN_SIZE * c + off), column_f32(col, off), trim(what))
      enddo
      do i = 1_int32, size(CI32, kind=int32)
         off = CI32(i)
         write(what, '(A,I0,A,I0)') 'column ', c, ' i32 @', off
         call cmp_i(rd_i32(craw, COLUMN_SIZE * c + off), column_i32(col, off), trim(what))
      enddo
      do i = 1_int32, size(CI16, kind=int32)
         off = CI16(i)
         write(what, '(A,I0,A,I0)') 'column ', c, ' i16 @', off
         dv = rd_i16(craw, COLUMN_SIZE * c + off)
         bv = column_i16(col, off)
         if (off >= 100_int32) then ! draw channels: unsigned shorts, -1 as 65535
            dv = iand(dv, 65535_int32)
            bv = iand(bv, 65535_int32)
         endif
         call cmp_i(dv, bv, trim(what))
      enddo
      do i = 1_int32, size(CBYTE, kind=int32)
         off = CBYTE(i)
         write(what, '(A,I0,A,I0)') 'column ', c, ' byte @', off
         dv = iand(int(craw(COLUMN_SIZE * c + off + 1_int32), int32), 255_int32)
         bv = column_byte(col, off)
         if (off == 116_int32) dv = iand(dv, 15_int32) ! SortDirection and SortDirectionsAvailCount
         call cmp_i(dv, bv, trim(what))
      enddo
      endassociate
   enddo
   endassociate

   contains
      subroutine cmp_f(a, b, name)
      !< A float field, to the bit.
      real(c_float),    intent(in) :: a, b !< Dear ImGui's, B's.
      character(len=*), intent(in) :: name !< Field.

      nfields = nfields + 1_int64
      if (transfer(a, 0_int32) /= transfer(b, 0_int32)) &
         call fail('frame ' // itoa(frame_now) // ' ' // trim(TNAME(k)) // ' ' // name // ' (Dear) ' // ftoa(a) // &
                   ' (B) ' // ftoa(b))
      endsubroutine cmp_f

      subroutine cmp_i(a, b, name)
      !< An integer field.
      integer(int32),   intent(in) :: a, b !< Dear ImGui's, B's.
      character(len=*), intent(in) :: name !< Field.

      nfields = nfields + 1_int64
      if (a /= b) call fail('frame ' // itoa(frame_now) // ' ' // trim(TNAME(k)) // ' ' // name // ' (Dear) ' // itoa(a) // &
                            ' (B) ' // itoa(b))
      endsubroutine cmp_i
   endsubroutine compare_table

   function table_f32(tb, off) result(v)
   !< B's table float field at Dear ImGui's offset.
   type(ui_table), intent(in) :: tb  !< Table.
   integer(int32), intent(in) :: off !< Offset.
   real(c_float)              :: v   !< Value.

   select case (off)
   case (124) ; v = tb%row_pos_y1
   case (128) ; v = tb%row_pos_y2
   case (172) ; v = tb%border_x1
   case (176) ; v = tb%border_x2
   case (188) ; v = tb%min_column_width
   case (192) ; v = tb%outer_padding_x
   case (196) ; v = tb%cell_padding_x
   case (200) ; v = tb%cell_spacing_x1
   case (204) ; v = tb%cell_spacing_x2
   case (212) ; v = tb%columns_given_width
   case (216) ; v = tb%columns_auto_fit_width
   case (220) ; v = tb%columns_stretch_sum_weights
   case (224) ; v = tb%resized_column_next_width
   case (232) ; v = tb%ref_scale
   case (244:256) ; v = tb%outer_rect((off - 244) / 4 + 1)
   case (260:272) ; v = tb%inner_rect((off - 260) / 4 + 1)
   case (276:288) ; v = tb%work_rect((off - 276) / 4 + 1)
   case (292:304) ; v = tb%inner_clip_rect((off - 292) / 4 + 1)
   case (308:320) ; v = tb%bg_clip_rect((off - 308) / 4 + 1)
   case (324:336) ; v = tb%bg0_clip_rect_for_draw_cmd((off - 324) / 4 + 1)
   case (340:352) ; v = tb%bg2_clip_rect_for_draw_cmd((off - 340) / 4 + 1)
   case (356:368) ; v = tb%host_clip_rect((off - 356) / 4 + 1)
   case (436) ; v = tb%instances(0)%last_outer_height
   case (440) ; v = tb%instances(0)%last_top_headers_row_height
   case (444) ; v = tb%instances(0)%last_frozen_height
   case default ; v = -12345.0_c_float
   endselect
   endfunction table_f32

   function table_i32(tb, off) result(v)
   !< B's table int field at Dear ImGui's offset.
   type(ui_table), intent(in) :: tb  !< Table.
   integer(int32), intent(in) :: off !< Offset.
   integer(int32)             :: v   !< Value.

   select case (off)
   case (4) ; v = tb%flags
   case (108) ; v = tb%columns_count
   case (112) ; v = tb%current_row
   case (116) ; v = tb%current_column
   case (152) ; v = tb%row_bg_color_counter
   case (448) ; v = tb%instances(0)%hovered_row_last
   case default ; v = -12345_int32
   endselect
   endfunction table_i32

   function table_i16(tb, off) result(v)
   !< B's table short field at Dear ImGui's offset.
   type(ui_table), intent(in) :: tb  !< Table.
   integer(int32), intent(in) :: off !< Offset.
   integer(int32)             :: v   !< Value.

   select case (off)
   case (516) ; v = tb%sort_specs_count
   case (518) ; v = tb%columns_enabled_count
   case (520) ; v = tb%columns_enabled_fixed_count
   case (522) ; v = tb%decl_columns_count
   case (526) ; v = tb%hovered_column_body
   case (528) ; v = tb%hovered_column_border
   case (530) ; v = tb%highlight_column_header
   case (532) ; v = tb%auto_fit_single_column
   case (534) ; v = tb%resized_column
   case (536) ; v = tb%last_resized_column
   case (538) ; v = tb%held_header_column
   case (542) ; v = tb%reorder_column
   case (544) ; v = tb%reorder_column_dst_order
   case (546) ; v = tb%left_most_enabled_column
   case (548) ; v = tb%right_most_enabled_column
   case (550) ; v = tb%left_most_stretched_column
   case (552) ; v = tb%right_most_stretched_column
   case (556) ; v = tb%freeze_rows_request
   case (558) ; v = tb%freeze_rows_count
   case (560) ; v = tb%freeze_columns_request
   case (562) ; v = tb%freeze_columns_count
   case (566) ; v = tb%dummy_draw_channel
   case (568) ; v = tb%bg2_draw_channel_current
   case (570) ; v = tb%bg2_draw_channel_unfrozen
   case default ; v = -12345_int32
   endselect
   endfunction table_i16

   function table_bool(tb, off) result(v)
   !< B's table bool field at Dear ImGui's offset.
   type(ui_table), intent(in) :: tb  !< Table.
   integer(int32), intent(in) :: off !< Offset.
   logical                    :: v   !< Value.

   select case (off)
   case (573) ; v = tb%is_layout_locked
   case (579) ; v = tb%is_using_headers
   case (589) ; v = tb%is_unfrozen_rows
   case (584) ; v = tb%is_default_display_order
   case (585) ; v = tb%is_default_visibility
   case (580) ; v = tb%is_context_popup_open
   case default ; v = .false.
   endselect
   endfunction table_bool

   function column_f32(col, off) result(v)
   !< B's column float field at Dear ImGui's offset.
   type(ui_table_column), intent(in) :: col !< Column.
   integer(int32),        intent(in) :: off !< Offset.
   real(c_float)                     :: v   !< Value.

   select case (off)
   case (4) ; v = col%width_given
   case (8) ; v = col%min_x
   case (12) ; v = col%max_x
   case (16) ; v = col%width_request
   case (20) ; v = col%width_auto
   case (24) ; v = col%width_max
   case (28) ; v = col%stretch_weight
   case (32) ; v = col%init_stretch_weight_or_width
   case (36:48) ; v = col%clip_rect((off - 36) / 4 + 1)
   case (60) ; v = col%work_min_x
   case (64) ; v = col%work_max_x
   case (68) ; v = col%item_width
   case (72) ; v = col%content_max_x_frozen
   case (76) ; v = col%content_max_x_unfrozen
   case (80) ; v = col%content_max_x_headers_used
   case (84) ; v = col%content_max_x_headers_ideal
   case default ; v = -12345.0_c_float
   endselect
   endfunction column_f32

   function column_i32(col, off) result(v)
   !< B's column int field at Dear ImGui's offset.
   type(ui_table_column), intent(in) :: col !< Column.
   integer(int32),        intent(in) :: off !< Offset.
   integer(int32)                    :: v   !< Value.

   select case (off)
   case (0) ; v = col%flags
   case (52) ; v = col%id
   case (56) ; v = col%user_data
   case default ; v = -12345_int32
   endselect
   endfunction column_i32

   function column_i16(col, off) result(v)
   !< B's column short field at Dear ImGui's offset.
   type(ui_table_column), intent(in) :: col !< Column.
   integer(int32),        intent(in) :: off !< Offset.
   integer(int32)                    :: v   !< Value.

   select case (off)
   case (90) ; v = col%display_order
   case (92) ; v = col%index_within_enabled_set
   case (94) ; v = col%prev_enabled_column
   case (96) ; v = col%next_enabled_column
   case (98) ; v = col%sort_order
   case (100) ; v = col%draw_channel_current
   case (102) ; v = col%draw_channel_frozen
   case (104) ; v = col%draw_channel_unfrozen
   case default ; v = -12345_int32
   endselect
   endfunction column_i16

   function column_byte(col, off) result(v)
   !< B's column byte field at Dear ImGui's offset (bools, the bit fields' bytes).
   type(ui_table_column), intent(in) :: col !< Column.
   integer(int32),        intent(in) :: off !< Offset.
   integer(int32)                    :: v   !< Value.

   select case (off)
   case (106) ; v = merge(1_int32, 0_int32, col%is_enabled)
   case (107) ; v = merge(1_int32, 0_int32, col%is_user_enabled)
   case (108) ; v = merge(1_int32, 0_int32, col%is_user_enabled_next_frame)
   case (109) ; v = merge(1_int32, 0_int32, col%is_visible_x)
   case (110) ; v = merge(1_int32, 0_int32, col%is_visible_y)
   case (111) ; v = merge(1_int32, 0_int32, col%is_request_output)
   case (112) ; v = merge(1_int32, 0_int32, col%is_skip_items)
   case (114) ; v = iand(col%nav_layer_current, 255_int32)
   case (115) ; v = ior(iand(col%auto_fit_queue, 15_int32), ishft(iand(col%cannot_skip_items_queue, 15_int32), 4))
   case (116) ; v = ior(iand(col%sort_direction, 3_int32), ishft(iand(col%sort_directions_avail_count, 3_int32), 2))
   case default ; v = -12345_int32
   endselect
   endfunction column_byte

   subroutine item_rect(label)
   !< The last item's rect compared; recorded for the script.
   character(len=*), intent(in) :: label !< The item.
   type(im_vec2)                :: vmin, vmax !< Dear ImGui's rect.

   vmin = igGetItemRectMin()
   vmax = igGetItemRectMax()
   nitems = nitems + 1_int64
   if (vmin%x /= ctx%last_item_rect(1) .or. vmin%y /= ctx%last_item_rect(2) .or. vmax%x /= ctx%last_item_rect(3) .or. &
       vmax%y /= ctx%last_item_rect(4)) call fail('frame ' // itoa(frame_now) // ' ' // label // ': item rect differs ' // &
       ftoa(vmin%x) // ' ' // ftoa(vmin%y) // ' ' // ftoa(vmax%x) // ' ' // ftoa(vmax%y) // ' B ' // &
       ftoa(ctx%last_item_rect(1)) // ' ' // ftoa(ctx%last_item_rect(2)) // ' ' // ftoa(ctx%last_item_rect(3)) // ' ' // &
       ftoa(ctx%last_item_rect(4)))
   if (logical(igIsItemHovered(0_c_int)) .neqv. ui_is_item_hovered(ctx)) &
      call fail('frame ' // itoa(frame_now) // ' ' // label // ': hovered differs')
   call record(label, ctx%last_item_rect)
   endsubroutine item_rect

   subroutine check_cursor(where)
   !< The cursor's position compared.
   character(len=*), intent(in) :: where !< Where.
   type(im_vec2)                :: pg    !< Dear ImGui's.
   real(c_float)                :: pb(2) !< B's.

   pg = igGetCursorPos()
   pb = ui_get_cursor_pos(ctx)
   if (pg%x /= pb(1) .or. pg%y /= pb(2)) call fail('frame ' // itoa(frame_now) // ' ' // where // ': cursor (Dear) ' // &
                                                  ftoa(pg%x) // ' ' // ftoa(pg%y) // ' (B) ' // ftoa(pb(1)) // ' ' // &
                                                  ftoa(pb(2)))
   endsubroutine check_cursor

   ! settings

   function dear_ini() result(text)
   !< Dear ImGui's ini text (`SaveIniSettingsToMemory`).
   character(len=:), allocatable  :: text !< Text.
   type(c_ptr)                    :: p    !< Its address.
   character(kind=c_char), pointer :: cs(:) !< Its characters.
   integer(c_size_t), target      :: n    !< Its length.
   integer(int32)                 :: i    !< Counter.

   p = igSaveIniSettingsToMemory(c_loc(n))
   call c_f_pointer(p, cs, [int(n, int32)])
   allocate(character(len=int(n, int32)) :: text)
   do i = 1_int32, int(n, int32)
      text(i:i) = cs(i)
   enddo
   endfunction dear_ini

   function table_sections(text) result(s)
   !< The `[Table]` sections of an ini text, without their session date lines (`LastUsed=`).
   character(len=*), intent(in)  :: text !< Ini text.
   character(len=:), allocatable :: s    !< Sections.
   integer(int32)                :: p, q !< Line bounds.
   logical                       :: in_table !< In a table section.

   s = ''
   in_table = .false.
   p = 1_int32
   do while (p <= len(text, kind=int32))
      q = index(text(p:), new_line('a'), kind=int32)
      if (q == 0_int32) then
         q = len(text, kind=int32)
      else
         q = p + q - 2_int32
      endif
      if (q >= p) then
         if (text(p:p) == '[') in_table = index(text(p:q), '[Table]') == 1
         if (in_table) then
            if (index(text(p:q), 'LastUsed=') /= 1) s = s // text(p:q) // new_line('a')
         endif
      endif
      p = q + 2_int32
   enddo
   endfunction table_sections

   subroutine check_ini()
   !< Dear ImGui's `[Table]` sections against B's.
   character(len=:), allocatable :: tg, tb_text, btxt !< Texts.

   tg = table_sections(dear_ini())
   call ui_settings_save(ctx, btxt)
   tb_text = table_sections(btxt)
   nini = nini + count_sections(tg)
   if (tg /= tb_text .or. len(tg) == 0) then
      call fail('frame ' // itoa(frame_now) // ': the [Table] settings differ')
      write(output_unit, '(A)') 'Dear ImGui:', tg, 'B:', tb_text
   endif
   if (frame_now == NF) write(output_unit, '(2A)') 'figure_test_ui_table: B [Table] settings:' // new_line('a'), tb_text
   endsubroutine check_ini

   pure function count_sections(text) result(n)
   !< The sections of an ini text.
   character(len=*), intent(in) :: text !< Text.
   integer(int32)               :: n    !< Sections.
   integer(int32)               :: i    !< Counter.

   n = 0_int32
   do i = 1_int32, len(text, kind=int32) - 6_int32
      if (text(i:i + 6_int32) == '[Table]') n = n + 1_int32
   enddo
   endfunction count_sections

   subroutine load_ini()
   !< Both sides load the same ini text: Dear ImGui's own (its windows, tables and docking data: Dear ImGui's docking
   !< clears its nodes on reading and rebuilds them from that text), a table's width and another's order changed (the
   !< tables reload their settings at their next Begin).
   character(len=:), allocatable :: text, edited !< Texts.
   integer(int32)                :: p             !< Position.

   text = dear_ini()
   edited = text
   p = index(edited, 'Width=')
   if (p > 0) edited = edited(1:p + 5) // '61' // edited(p + 6 + verify(edited(p + 6:), '0123456789') - 1:)
   p = index(edited, 'Order=1', back=.true.)
   if (p > 0) edited = edited(1:p + 5) // '2' // edited(p + 7:)
   call igLoadIniSettingsFromMemory(edited // c_null_char, int(len(edited), c_size_t))
   call ui_settings_load(ctx, edited)
   if (edited == text) call fail('the loaded ini text is not edited')
   endsubroutine load_ini

   subroutine check_figure_ini()
   !< FIGURE's INI of the tables' settings read back into B: the `[Table]` text as before.
   character(len=:), allocatable :: before, after, fig, btxt !< Texts.
   integer(int32)                :: st                       !< Status.

   call ui_settings_save(ctx, btxt)
   before = table_sections(btxt)
   call ui_settings_save_string(ctx, fig)
   call ui_settings_load_string(ctx, fig, st)
   if (st /= 0_int32) call fail('FIGURE''s INI not read back: status ' // itoa(st))
   call ui_settings_save(ctx, btxt)
   after = table_sections(btxt)
   if (before /= after) then
      call fail('the [Table] settings after FIGURE''s INI read back differ')
      write(output_unit, '(A)') before, after
   endif
   if (index(fig, '[table.') == 0) call fail('FIGURE''s INI has no table section')
   write(output_unit, '(2A)') 'figure_test_ui_table: FIGURE''s INI:' // new_line('a'), fig
   endsubroutine check_figure_ini

   ! helpers

   subroutine record(label, r)
   !< Keep B's rect of an item by label.
   character(len=*), intent(in) :: label !< Label.
   real(c_float),    intent(in) :: r(4)  !< Rect.
   integer(int32)               :: i     !< Counter.

   do i = 1_int32, nrec
      if (rec_label(i) == label) then
         rec_rect(:, i) = r
         return
      endif
   enddo
   if (nrec >= MAXREC) return
   nrec = nrec + 1_int32
   rec_label(nrec) = label
   rec_rect(:, nrec) = r
   endsubroutine record

   subroutine check_l(label, a, b)
   !< Two logicals equal.
   character(len=*), intent(in) :: label !< What.
   logical,          intent(in) :: a, b  !< Dear ImGui's, B's.

   if (a .neqv. b) call fail('frame ' // itoa(frame_now) // ' ' // label // ' differs (Dear ' // merge('T', 'F', a) // ')')
   endsubroutine check_l

   subroutine check_i(label, a, b)
   !< Two integers equal.
   character(len=*), intent(in) :: label !< What.
   integer(int32),   intent(in) :: a, b  !< Dear ImGui's, B's.

   if (a /= b) call fail('frame ' // itoa(frame_now) // ' ' // label // ' differs (Dear) ' // itoa(a) // ' (B) ' // itoa(b))
   endsubroutine check_i

   function cstr(p) result(s)
   !< A C string as a Fortran string.
   type(c_ptr), intent(in)         :: p  !< Address.
   character(len=:), allocatable   :: s  !< String.
   character(kind=c_char), pointer :: cs(:) !< Characters.
   integer(int32)                  :: n  !< Length.

   s = ''
   if (.not. c_associated(p)) return
   call c_f_pointer(p, cs, [4096])
   n = 0_int32
   do while (cs(n + 1_int32) /= c_null_char)
      n = n + 1_int32
   enddo
   deallocate(s)
   allocate(character(len=n) :: s)
   do n = 1_int32, len(s, kind=int32)
      s(n:n) = cs(n)
   enddo
   endfunction cstr

   function rd_i32(raw, off) result(v)
   !< An int at a byte offset.
   integer(c_int8_t), intent(in) :: raw(:) !< Bytes.
   integer(int32),    intent(in) :: off    !< Offset.
   integer(int32)                :: v      !< Value.

   v = transfer(raw(off + 1:off + 4), v)
   endfunction rd_i32

   function rd_i16(raw, off) result(v)
   !< A short at a byte offset (sign-extended).
   integer(c_int8_t), intent(in) :: raw(:) !< Bytes.
   integer(int32),    intent(in) :: off    !< Offset.
   integer(int32)                :: v      !< Value.

   v = int(transfer(raw(off + 1:off + 2), 0_int16), int32)
   endfunction rd_i16

   function b_texture_of(tex_data, tex_id, t) result(found)
   !< B's frame's textures: its atlas, or the user texture as Dear ImGui's frame finds it.
   type(c_ptr),          intent(in)  :: tex_data !< The atlas' address, or null.
   integer(c_long_long), intent(in)  :: tex_id   !< A user texture's id.
   type(render_texture), intent(out) :: t        !< Its pixels.
   logical                           :: found    !< It has pixels.

   if (tex_id /= 0_c_long_long .and. associated(dframe%texture_of)) then
      found = dframe%texture_of(c_null_ptr, tex_id, t)
   else
      found = ui_texture_of(tex_data, tex_id, t)
   endif
   endfunction b_texture_of


   subroutine setup()
   !< B's context as Dear ImGui's: style (checked), fonts (Dear ImGui's current font's sources), display, configuration,
   !< time, frame; the characters the UI uses loaded in both atlases.
   type(dear_font),   pointer :: fp       !< Dear ImGui's font.
   type(dear_config), pointer :: cp       !< A source.
   type(c_ptr),       pointer :: sl(:)    !< Sources.
   integer(c_int8_t), pointer :: bytes(:) !< A source's bytes.
   real(c_float),     pointer :: col(:)   !< A colour.
   type(font_config)          :: cfg      !< Configuration.
   type(dear_glyph),  pointer :: gp       !< A glyph (looked up to load it).
   type(im_vec2)              :: v        !< Size.
   real(c_float)              :: ts(2)    !< Size.
   integer(int32)             :: j, g, bf, k, bk !< Counters, font, bake.

   call style_default_theme(ctx%style, 1.0_c_float)
   do k = 0_int32, int(ImGuiCol_COUNT, int32) - 1_int32
      call c_f_pointer(igGetStyleColorVec4(int(k, c_int)), col, [4])
      if (any(col /= ctx%style%colors(:, k))) call fail('style colour differs: ' // itoa(k))
   enddo
   ctx%display_size = [rd_f32(io_raw, OI_DISPLAY), rd_f32(io_raw, OI_DISPLAY + 4_int32)]
   ctx%config_windows_resize_from_edges = rd_bool(io_raw, OI_RESIZE_EDGES)
   ctx%config_windows_move_from_title_bar_only = rd_bool(io_raw, OI_MOVE_TITLE)
   ctx%config_scrollbar_scroll_by_page = rd_bool(io_raw, OI_BY_PAGE)
   ! fonts
   dfont = igGetFont()
   call c_f_pointer(dfont, fp)
   call c_f_pointer(fp%sources%data, sl, [fp%sources%size])
   call atlas_init(ctx%atlas)
   bf = 0_int32
   do j = 1_int32, int(fp%sources%size, int32)
      call c_f_pointer(sl(j), cp)
      call c_f_pointer(cp%font_data, bytes, [cp%font_data_size])
      cfg = font_config()
      cfg%name = cname(cp%name)
      cfg%merge_mode = logical(cp%merge_mode)
      cfg%pixel_snap_h = logical(cp%pixel_snap_h)
      cfg%oversample_h = int(cp%oversample_h, int32)
      cfg%oversample_v = int(cp%oversample_v, int32)
      cfg%ellipsis_char = iand(int(cp%ellipsis_char, int32), 65535_int32)
      cfg%size_pixels = cp%size_pixels
      cfg%glyph_offset = cp%glyph_offset
      cfg%glyph_min_advance_x = cp%min_adv
      cfg%glyph_max_advance_x = cp%max_adv
      cfg%glyph_extra_advance_x = cp%extra_adv
      cfg%font_no = int(cp%font_no, int32)
      cfg%rasterizer_multiply = cp%multiply
      cfg%rasterizer_density = cp%density
      cfg%extra_size_scale = cp%extra_scale
      cfg%flags = int(cp%flags, int32)
      if (cfg%merge_mode) cfg%dst_font = bf
      g = atlas_add_font(ctx%atlas, bytes, 0.0_c_float, cfg)
      if (j == 1_int32) bf = g
      write(output_unit, '(A,I0,2A)') 'figure_test_ui_table: font source ', j, ': ', cfg%name
   enddo
   call atlas_set_density(ctx%atlas, bf, fp%density)
   call ui_set_font(ctx, bf, igGetFontSize())
   write(output_unit, '(A,F6.2)') 'figure_test_ui_table: font size ', ctx%font_size
   ! the glyphs, then the ellipsis, loaded on both sides
   v = igCalcTextSize(GLYPHS // c_null_char, c_null_ptr, .false._c_bool, -1.0_c_float)
   ts = ui_calc_text_size(ctx, GLYPHS)
   if (v%x /= ts(1) .or. v%y /= ts(2)) call fail('the glyphs'' text size differs')
   bk = atlas_baked(ctx%atlas, bf, ctx%font_size)
   g = atlas_find_glyph(ctx%atlas, bk, ctx%atlas%font(bf)%ellipsis_char)
   call c_f_pointer(ImFontBaked_FindGlyph(ImFont_GetFontBaked(dfont, ctx%font_size, -1.0_c_float), &
                                          wchar(ctx%atlas%font(bf)%ellipsis_char)), gp)
   endsubroutine setup


   subroutine hook(width, height, clear) bind(C)
   !< After Dear ImGui's Render: its draw data against B's frame, the lists then the pictures.
   integer(c_int), value      :: width    !< Picture's width [pixels].
   integer(c_int), value      :: height   !< Picture's height [pixels].
   real(c_float),  intent(in) :: clear(3) !< Clear colour.

   if (.not. armed) return
   nframes = nframes + 1_int32
   call render_frame_from_imgui(dframe)
   call make_pairs()
   call compare_lists()
   call compare_pictures(int(width, int32), int(height, int32), clear)
   endsubroutine hook


   subroutine make_pairs()
   !< The texture rectangles of both atlases, paired: the white pixels and cursors, the lines', the corners', each
   !< glyph of B's bake at the font size with Dear ImGui's same glyph (if loaded: none is loaded here).
   type(dear_font),    pointer :: fp      !< Dear ImGui's font.
   type(dear_atlas),   pointer :: ap      !< Its atlas.
   type(dear_texture), pointer :: tp      !< Its texture.
   type(dear_shared),  pointer :: sp      !< Its shared data.
   type(dear_glyph),   pointer :: gp      !< A glyph.
   real(c_float),      pointer :: ld(:,:), cd(:,:) !< Lines' and corners' coordinates.
   type(c_ptr)                 :: baked   !< Dear ImGui's bake.
   integer(int32)              :: bx, by, bw, bh, bk, g, c !< B's rectangle, bake, glyph, code point.
   real(c_float)               :: btw, bth !< B's texture size.
   logical                     :: found   !< Found.

   call c_f_pointer(dfont, fp)
   call c_f_pointer(fp%owner_atlas, ap)
   call c_f_pointer(ap%tex_data, tp)
   call c_f_pointer(igGetDrawListSharedData(), sp)
   call c_f_pointer(sp%uv_lines, ld, [4, 46])
   call c_f_pointer(sp%uv_corners, cd, [4, 64])
   dtw = real(tp%width, c_float)
   dth = real(tp%height, c_float)
   btw = real(ctx%atlas%tex_w, c_float)
   bth = real(ctx%atlas%tex_h, c_float)
   npairs = 0_int32
   call atlas_rect(ctx%atlas, ctx%atlas%pack_cursors, bx, by, bw, bh, found)
   call add_pair(real(nint(sp%uv_white(1) * dtw - 0.5_c_float), c_float), real(nint(sp%uv_white(2) * dth - 0.5_c_float), &
                 c_float), real(bx, c_float), real(by, c_float), real(bw, c_float), real(bh, c_float), 0_int32)
   call atlas_rect(ctx%atlas, ctx%atlas%pack_lines, bx, by, bw, bh, found)
   call add_pair(real(nint(ld(1, 1) * dtw + 0.5_c_float) - 17_int32, c_float), real(nint(ld(3, 1) * dth - 0.5_c_float), &
                 c_float), real(bx, c_float), real(by, c_float), real(bw, c_float), real(bh, c_float), 0_int32)
   call atlas_rect(ctx%atlas, ctx%atlas%pack_corners, bx, by, bw, bh, found)
   call add_pair(real(nint(cd(1, 1) * dtw) - 1_int32, c_float), real(nint(cd(2, 1) * dth) - 1_int32, c_float), &
                 real(bx, c_float), real(by, c_float), real(bw, c_float), real(bh, c_float), 0_int32)
   bk = atlas_baked(ctx%atlas, ctx%font, ctx%font_size)
   baked = ImFont_GetFontBaked(dfont, ctx%font_size, -1.0_c_float)
   associate(bb => ctx%atlas%baked(bk))
   do g = 1_int32, bb%nglyph
      if (.not. bb%g_visible(g)) cycle
      c = bb%g_cp(g)
      if (.not. logical(ImFontBaked_IsGlyphLoaded(baked, wchar(c)))) cycle
      call c_f_pointer(ImFontBaked_FindGlyph(baked, wchar(c)), gp)
      if (npairs >= MAXPAIR) exit
      npairs = npairs + 1_int32
      pd(:, npairs) = [gp%u0 * dtw, gp%v0 * dth, gp%u1 * dtw, gp%v1 * dth]
      pb(:, npairs) = [bb%g_uv(1, g) * btw, bb%g_uv(2, g) * bth, bb%g_uv(3, g) * btw, bb%g_uv(4, g) * bth]
      pk(npairs) = c
   enddo
   endassociate
   endsubroutine make_pairs

   subroutine add_pair(dx, dy, bx, by, bw, bh, k)
   !< A pair of rectangles of the same size [texels].
   real(c_float),  intent(in) :: dx, dy !< Dear ImGui's upper-left corner.
   real(c_float),  intent(in) :: bx, by !< B's.
   real(c_float),  intent(in) :: bw, bh !< Size.
   integer(int32), intent(in) :: k      !< Kind.

   npairs = npairs + 1_int32
   pd(:, npairs) = [dx, dy, dx + bw, dy + bh]
   pb(:, npairs) = [bx, by, bx + bw, by + bh]
   pk(npairs) = k
   endsubroutine add_pair

   subroutine compare_lists()
   !< The two frames' lists: count, commands, indices, vertices (the user texture's coordinates to the bit).
   integer(int32)       :: l, c, j, p, q, k !< List, command, counters, pairs.
   real(c_float)        :: dt(2), bt(2), e  !< Texels, difference.
   character(len=64)    :: who              !< The list's window.
   logical, allocatable :: user(:)          !< Vertices of a user texture's command.

   if (dframe%nlists /= bframe%nlists) then
      call fail('frame ' // itoa(nframes) // ': lists (Dear, B) ' // itoa(dframe%nlists) // ' ' // itoa(bframe%nlists))
      do l = 1_int32, bframe%nlists
         write(output_unit, '(2A)') '   B list: ', trim(owner_name(owners(l)))
      enddo
      return
   endif
   do l = 1_int32, dframe%nlists
      nlists = nlists + 1_int32
      who = 'frame ' // itoa(nframes) // ' ' // owner_name(owners(l))
      associate(a => dframe%lists(l), b => bframe%lists(l))
      if (a%ncmd /= b%ncmd .or. size(a%vtx) /= size(b%vtx) .or. size(a%idx) /= size(b%idx)) then
         call fail(trim(who) // ': commands, vertices, indices (Dear, B) ' // itoa(a%ncmd) // ' ' // itoa(b%ncmd) // ' ' // &
                   itoa(size(a%vtx, kind=int32)) // ' ' // itoa(size(b%vtx, kind=int32)) // ' ' // &
                   itoa(size(a%idx, kind=int32)) // ' ' // itoa(size(b%idx, kind=int32)))
         call dump_cmds(a, b)
         cycle
      endif
      allocate(user(size(a%vtx)))
      user = .false.
      do c = 1_int32, a%ncmd
         ncmds = ncmds + 1_int32
         if (any(a%clip(:, c) /= b%clip(:, c)) .or. a%vtx_offset(c) /= b%vtx_offset(c) .or. &
             a%idx_offset(c) /= b%idx_offset(c) .or. a%count(c) /= b%count(c)) then
            call fail(trim(who) // ': command ' // itoa(c))
            call dump_cmds(a, b)
            exit
         endif
         if (c_associated(a%tex_data(c))) then
            if (.not. c_associated(b%tex_data(c), ctx%atlas_ref)) call fail(trim(who) // ': the texture of command ' // &
                                                                            itoa(c))
         else
            if (a%tex_id(c) /= tref%TexID .or. b%tex_id(c) /= tref%TexID .or. c_associated(b%tex_data(c))) &
               call fail(trim(who) // ': the user texture of command ' // itoa(c))
            do k = a%idx_offset(c) + 1_int32, a%idx_offset(c) + a%count(c)
               j = a%vtx_offset(c) + iand(int(a%idx(k), int32), 65535_int32) + 1_int32
               if (j >= 1_int32 .and. j <= size(user, kind=int32)) user(j) = .true.
            enddo
         endif
      enddo
      do j = 1_int32, size(a%idx, kind=int32)
         nidx = nidx + 1_int64
         if (a%idx(j) /= b%idx(j)) then
            call fail(trim(who) // ': index ' // itoa(j))
            exit
         endif
      enddo
      do j = 1_int32, size(a%vtx, kind=int32)
         nvtx = nvtx + 1_int64
         if (a%vtx(j)%x /= b%vtx(j)%x .or. a%vtx(j)%y /= b%vtx(j)%y .or. a%vtx(j)%col /= b%vtx(j)%col) then
            call fail(trim(who) // ': vertex ' // itoa(j) // ' ' // ftoa(a%vtx(j)%x) // ' ' // ftoa(a%vtx(j)%y) // ' ' // &
                      ftoa(b%vtx(j)%x) // ' ' // ftoa(b%vtx(j)%y) // ' col ' // itoa(a%vtx(j)%col) // ' ' // &
                      itoa(b%vtx(j)%col))
            exit
         endif
         if (user(j)) then
            nuserv = nuserv + 1_int64
            if (a%vtx(j)%u /= b%vtx(j)%u .or. a%vtx(j)%v /= b%vtx(j)%v) then
               call fail(trim(who) // ': vertex ' // itoa(j) // ': the user texture''s coordinates differ')
               exit
            endif
            cycle
         endif
         dt = [a%vtx(j)%u * dtw, a%vtx(j)%v * dth]
         bt = [b%vtx(j)%u * real(ctx%atlas%tex_w, c_float), b%vtx(j)%v * real(ctx%atlas%tex_h, c_float)]
         q = 0_int32
         do p = 1_int32, npairs
            if (bt(1) >= pb(1, p) - TOL .and. bt(1) <= pb(3, p) + TOL .and. bt(2) >= pb(2, p) - TOL .and. &
                bt(2) <= pb(4, p) + TOL) then
               q = p
               exit
            endif
         enddo
         if (q == 0_int32) then
            call fail(trim(who) // ': vertex ' // itoa(j) // ': B''s texture coordinates in no rectangle')
            exit
         endif
         if (pk(q) /= 0_int32) nglyphv = nglyphv + 1_int64
         e = max(abs((dt(1) - pd(1, q)) - (bt(1) - pb(1, q))), abs((dt(2) - pd(2, q)) - (bt(2) - pb(2, q))))
         max_tex = max(max_tex, e)
         if (e > TOL) then
            call fail(trim(who) // ': vertex ' // itoa(j) // ': texture coordinates differ by ' // ftoa(e) // &
                      ' texels (code point ' // itoa(pk(q)) // ')')
            exit
         endif
      enddo
      deallocate(user)
      endassociate
   enddo
   endsubroutine compare_lists

   subroutine dump_cmds(a, b)
   !< Both lists' commands printed (the first failures only).
   use figure_render, only : render_list
   type(render_list), intent(in) :: a, b !< Dear ImGui's, B's.
   integer(int32)                :: c    !< Command.

   if (nprint > 12_int32) return
   do c = 1_int32, max(a%ncmd, b%ncmd)
      if (c <= a%ncmd) write(output_unit, '(A,I3,4F9.2,3(1X,I0))') '   Dear', c, a%clip(:, c), a%vtx_offset(c), &
         a%idx_offset(c), a%count(c)
      if (c <= b%ncmd) write(output_unit, '(A,I3,4F9.2,3(1X,I0))') '   B   ', c, b%clip(:, c), b%vtx_offset(c), &
         b%idx_offset(c), b%count(c)
   enddo
   endsubroutine dump_cmds

   subroutine compare_pictures(width, height, clear)
   !< Both frames drawn by the CPU renderer; the pixels compared.
   integer(int32), intent(in) :: width    !< Width [pixels].
   integer(int32), intent(in) :: height   !< Height [pixels].
   real(c_float),  intent(in) :: clear(3) !< Clear colour.
   integer(int8), allocatable, target :: rd(:), rb(:) !< Pictures.
   integer(int32)             :: k, d, m, nbad, st    !< Counter, difference, largest, pixels over, status.
   character(len=256)         :: dir                  !< Dump directory.
   character(len=:), allocatable :: path              !< Picture path.
   integer(int32)             :: dl                   !< Its length.

   allocate(rd(3 * width * height), rb(3 * width * height))
   call cpu%render(dframe, width, height, clear, rd)
   call cpu%render(bframe, width, height, clear, rb)
   nbad = 0_int32
   do k = 1_int32, width * height
      m = 0_int32
      d = abs(iand(int(rd(3 * k - 2), int32), 255_int32) - iand(int(rb(3 * k - 2), int32), 255_int32))
      m = max(m, d)
      d = abs(iand(int(rd(3 * k - 1), int32), 255_int32) - iand(int(rb(3 * k - 1), int32), 255_int32))
      m = max(m, d)
      d = abs(iand(int(rd(3 * k), int32), 255_int32) - iand(int(rb(3 * k), int32), 255_int32))
      m = max(m, d)
      if (m > 0_int32) npix_diff = npix_diff + 1_int64
      if (m > PIX_THRESHOLD) nbad = nbad + 1_int32
      max_pix = max(max_pix, m)
   enddo
   npix_bad = npix_bad + int(nbad, int64)
   if (nbad > 0_int32) call fail('frame ' // itoa(nframes) // ': pixels over the threshold ' // itoa(nbad))
   call get_environment_variable('FIGURE_TEST_UI_TABLE_DUMP', dir, dl)
   if (dl > 0_int32 .and. (nbad > 0_int32 .or. mod(nframes, 10_int32) == 1_int32)) then
      path = dir(1:dl) // '/frame' // itoa(nframes) // '_dear.png'
      st = int(fig_image_write(path, len(path, kind=c_int), c_loc(rd), 3_c_int, int(width, c_int), int(height, c_int), &
                               0_c_int), int32)
      path = dir(1:dl) // '/frame' // itoa(nframes) // '_b.png'
      st = int(fig_image_write(path, len(path, kind=c_int), c_loc(rb), 3_c_int, int(width, c_int), int(height, c_int), &
                               0_c_int), int32)
   endif
   endsubroutine compare_pictures


   function owner_name(w) result(s)
   !< A list's owner.
   integer(int32), intent(in)    :: w !< Window (0: background, -1: foreground).
   character(len=64)             :: s !< Name.

   if (w == 0_int32) then
      s = 'background'
   elseif (w < 0_int32) then
      s = 'foreground'
   else
      s = ctx%windows(w)%name
   endif
   endfunction owner_name


   subroutine e_pos(x, y)
   !< A mouse move to both.
   real(c_float), intent(in) :: x !< Abscissa.
   real(c_float), intent(in) :: y !< Ordinate.

   call ImGuiIO_AddMousePosEvent(io_ptr, x, y)
   call io_add_mouse_pos(ctx%io, x, y)
   endsubroutine e_pos

   subroutine e_btn(down)
   !< A left button event to both.
   logical, intent(in) :: down !< Pressed.

   call ImGuiIO_AddMouseButtonEvent(io_ptr, 0_c_int, logical(down, c_bool))
   call io_add_mouse_button(ctx%io, 0_int32, down)
   endsubroutine e_btn

   subroutine e_wheel(x, y)
   !< A wheel event to both.
   real(c_float), intent(in) :: x !< Horizontal steps.
   real(c_float), intent(in) :: y !< Vertical steps.

   call ImGuiIO_AddMouseWheelEvent(io_ptr, x, y)
   call io_add_mouse_wheel(ctx%io, x, y)
   endsubroutine e_wheel


   subroutine e_btn2(button, down)
   !< A button event (0 left, 1 right) to both.
   integer(int32), intent(in) :: button !< Button.
   logical,        intent(in) :: down   !< Pressed.

   call ImGuiIO_AddMouseButtonEvent(io_ptr, int(button, c_int), logical(down, c_bool))
   call io_add_mouse_button(ctx%io, button, down)
   endsubroutine e_btn2


   subroutine fail(msg)
   !< A failure (the first ones printed).
   character(len=*), intent(in) :: msg !< Message.

   nfail = nfail + 1_int32
   if (nprint < 40_int32) write(output_unit, '(2A)') 'figure_test_ui_table: FAIL ', msg
   nprint = nprint + 1_int32
   endsubroutine fail

   pure function itoa(i) result(s)
   !< An integer as text.
   integer(int32), intent(in)    :: i !< Value.
   character(len=:), allocatable :: s !< Text.
   character(len=16)             :: b !< Buffer.

   write(b, '(I0)') i
   s = trim(b)
   endfunction itoa

   pure function ftoa(x) result(s)
   !< A float as text.
   real(c_float), intent(in)     :: x !< Value.
   character(len=:), allocatable :: s !< Text.
   character(len=24)             :: b !< Buffer.

   write(b, '(ES15.8)') x
   s = trim(adjustl(b))
   endfunction ftoa

   function cname(name) result(s)
   !< A C string of a fixed buffer as a Fortran string.
   character(kind=c_char), intent(in) :: name(:) !< Buffer.
   character(len=:), allocatable      :: s       !< String.
   integer(int32)                     :: n       !< Length.

   n = 0_int32
   do while (n < size(name, kind=int32))
      if (name(n + 1_int32) == c_null_char) exit
      n = n + 1_int32
   enddo
   allocate(character(len=n) :: s)
   do n = 1_int32, len(s, kind=int32)
      s(n:n) = name(n)
   enddo
   endfunction cname

   function wchar(c) result(wc)
   !< A code point as `ImWchar` (unsigned 16 bits in a signed integer).
   integer(int32), intent(in) :: c  !< Code point.
   integer(c_int16_t)         :: wc !< `ImWchar`.

   wc = int(iand(c, 65535_int32) - 65536_int32 * (iand(c, 65535_int32) / 32768_int32), c_int16_t)
   endfunction wchar

   function rd_f32(raw, off) result(v)
   !< A float at a byte offset.
   integer(c_int8_t), intent(in) :: raw(:) !< Bytes.
   integer(int32),    intent(in) :: off    !< Offset.
   real(c_float)                 :: v      !< Value.

   v = transfer(raw(off + 1:off + 4), v)
   endfunction rd_f32

   function rd_bool(raw, off) result(v)
   !< A bool at a byte offset.
   integer(c_int8_t), intent(in) :: raw(:) !< Bytes.
   integer(int32),    intent(in) :: off    !< Offset.
   logical                       :: v      !< Value.

   v = raw(off + 1) /= 0_c_int8_t
   endfunction rd_bool
endmodule figure_test_ui_table_state

program figure_test_ui_table
!< figure_test_ui_table, the Fortran core's tables and the list clipper in tables against Dear ImGui's: the tables'
!< data, sort specs, cells, items, lists, pictures, settings.
!<
!< szaghi/figure#15 P21: see figure_test_ui_table_state.
use figure_test_ui_table_state, only : run

implicit none

call run()
endprogram figure_test_ui_table
