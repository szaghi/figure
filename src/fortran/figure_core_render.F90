!< figure_core_render, what the Fortran path's renderers ask of the core: the frame, the textures' requests, the back end.
module figure_core_render
!< figure_core_render, what the Fortran path's renderers ask of the core: the frame, the textures' requests, the back end.
!<
!< szaghi/figure#15 G3 H9, implementation B of the seam (src/paths/fortran/core/seam/): A's public interface
!< (src/paths/core_a/figure_core_render.F90) over B's core and figure_core_state's context:
!<
!< - the frame just rendered (`core_render_frame`): the frame `core_render` had `ui_render` fill (figure_core_state's
!<   `cs_frame`) handed to the caller's frame, the lists' vertices and indices in place, the commands copied into the
!<   caller's arrays (kept from call to call, grown only), the texture lookup the atlas' textures (`ui_texture_of`) and
!<   the program's (figure_hub_textures' `loop_cpu_texture`); a program's own callback (`core_render_callback`) is
!<   none on B (B's commands carry no program callback);
!< - the textures' protocol over the atlas' textures (figure_ui_atlas' `atlas_texture_data`: status, renderer id,
!<   update rectangles, frames unused): a texture is its record's address, the one a frame's command carries in
!<   `tex_data` (`c_loc` of `ctx%atlas%tex(k)`, as `atlas_bind_refs`); listed by creation (`UniqueID` order, as
!<   `PlatformIO.Textures`); every texture has one reference (one context);
!< - a GPU renderer's back end: the samplers' callbacks registered as `ctx%draw_callbacks` (the commands carry their
!<   kinds); B has no back-end flags to set.
!<
!< Main thread only, as the core.
use, intrinsic :: iso_c_binding, only : c_associated, c_f_pointer, c_funptr, c_int, c_int8_t, c_loc, c_long_long, &
                                        c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int32, int64
use figure_core_state, only : cs_ctx, cs_frame
use figure_hub_textures, only : loop_cpu_texture
use figure_render, only : RENDER_RESET, RENDER_SAMPLER_FROM_TEXTURE, RENDER_SAMPLER_LINEAR, RENDER_SAMPLER_NEAREST, &
                          render_frame, render_list, render_texture
use figure_ui_atlas, only : ATLAS_MAX_TEXTURES, ATLAS_RGBA32, atlas_texture_data, atlas_texture_set_status
use figure_ui_render, only : ui_texture_of

implicit none
private
public :: core_render_frame, core_render_callback
public :: core_texture_count, core_texture_at, core_texture_state, core_texture_pixels, core_texture_rect
public :: core_texture_set, core_texture_id
public :: core_renderer_backend

integer(c_int), parameter :: FORMAT_RGBA32 = 0_c_int !< `ImTextureFormat_RGBA32`.
integer(c_int), parameter :: FORMAT_ALPHA8 = 1_c_int !< `ImTextureFormat_Alpha8`.

contains
   ! ---- the frame -------------------------------------------------------------------------------------------------------
   subroutine core_render_frame(frame)
   !< The frame just rendered (after `core_render`, before the next frame) as the renderers' frame: the view, each
   !< list's vertices and indices in place, each command's clip rectangle, texture (`tex_data`: a texture of the core's,
   !< else `tex_id`), offsets, count and kind; `frame%texture_of` set (the core's textures and the program's);
   !< `frame%nlists` -1 when there is none. The frame's arrays are kept from call to call. A: `ImGui::GetDrawData()`
   !< read by figure_render_imgui. B: the `render_frame` `ui_render` filled, with a lookup of the atlas' textures and
   !< the program's (figure_hub_textures' `loop_cpu_texture`).
   type(render_frame), intent(inout) :: frame !< Frame.
   integer(int32)                    :: l, n  !< List, commands.

   frame%texture_of => texture_of
   frame%nlists = -1_int32
   if (.not. allocated(cs_ctx) .or. cs_frame%nlists < 0_int32) return
   frame%pos = cs_frame%pos
   frame%size = cs_frame%size
   frame%fb_scale = cs_frame%fb_scale
   if (allocated(frame%lists)) then
      if (size(frame%lists, kind=int32) < cs_frame%nlists) deallocate(frame%lists)
   endif
   if (.not. allocated(frame%lists)) allocate(frame%lists(max(cs_frame%nlists, 8_int32)))
   frame%nlists = cs_frame%nlists
   do l = 1_int32, cs_frame%nlists
      associate(s => cs_frame%lists(l), d => frame%lists(l))
      n = s%ncmd
      call reserve(d, n)
      d%vtx => s%vtx
      d%idx => s%idx
      d%ncmd = n
      d%clip(:, 1:n) = s%clip(:, 1:n)
      d%tex_data(1:n) = s%tex_data(1:n)
      d%tex_id(1:n) = s%tex_id(1:n)
      d%vtx_offset(1:n) = s%vtx_offset(1:n)
      d%idx_offset(1:n) = s%idx_offset(1:n)
      d%count(1:n) = s%count(1:n)
      d%kind(1:n) = s%kind(1:n)
      endassociate
   enddo
   endsubroutine core_render_frame

   subroutine core_render_callback(l, c)
   !< Command `c` of list `l` (from 1) of the frame just rendered, a program's own callback (kind RENDER_CALLBACK):
   !< called with its list and command. A: `ImDrawCmd::UserCallback`. B: nothing (B's commands carry no program
   !< callback).
   integer(int32), intent(in) :: l !< List, from 1.
   integer(int32), intent(in) :: c !< Command, from 1.
   endsubroutine core_render_callback

   ! ---- the textures' protocol ------------------------------------------------------------------------------------------
   function core_texture_count(of_frame) result(n)
   !< The core's textures: with `of_frame`, those the frame just rendered lists (`ImDrawData::Textures`; every texture
   !< when there is no frame), else every texture the core holds (`PlatformIO.Textures`). A: the same list after
   !< `ImGui::Render`. B: the atlas' textures held (`ctx%atlas`), both lists the same, as Dear ImGui's.
   logical, intent(in) :: of_frame !< The frame's list, else the core's.
   integer(c_int)      :: n        !< Textures.
   integer(int32)      :: k        !< Slot.

   n = 0_c_int
   if (.not. allocated(cs_ctx)) return
   do k = 1_int32, ATLAS_MAX_TEXTURES
      if (cs_ctx%atlas%tex(k)%unique_id > 0_int32) n = n + 1_c_int
   enddo
   if (of_frame) continue ! the frame lists every texture, as PlatformIO.Textures
   endfunction core_texture_count

   function core_texture_at(k, of_frame) result(tex)
   !< Texture `k` (from 0) of `core_texture_count`'s list. A: `ImTextureData*`. B: the atlas texture's record (the
   !< address a frame's command carries in `tex_data`), by creation.
   integer(c_int), intent(in) :: k        !< Texture, from 0.
   logical,        intent(in) :: of_frame !< The frame's list, else the core's.
   type(c_ptr)                :: tex      !< Texture.
   integer(int32)             :: t        !< Slot.

   tex = c_null_ptr
   if (.not. allocated(cs_ctx)) return
   if (of_frame) continue ! the same list
   t = slot_by_order(int(k, int32) + 1_int32)
   if (t > 0_int32) tex = c_loc(cs_ctx%atlas%tex(t))
   endfunction core_texture_at

   function core_texture_state(tex, status, format, width, height, tex_id, unused_frames, ref_count) result(nup)
   !< A texture's status (`ImTextureStatus_*`), format (`ImTextureFormat_*`), size, the renderer's id, frames unused and
   !< references; the result: its update rectangles (`core_texture_rect`). B: the atlas texture's record.
   type(c_ptr),          intent(in)  :: tex           !< Texture.
   integer(c_int),       intent(out) :: status        !< ImTextureStatus.
   integer(c_int),       intent(out) :: format        !< ImTextureFormat.
   integer(c_int),       intent(out) :: width         !< Width [pixels].
   integer(c_int),       intent(out) :: height        !< Height [pixels].
   integer(c_long_long), intent(out) :: tex_id        !< The renderer's id.
   integer(c_int),       intent(out) :: unused_frames !< Frames unused.
   integer(c_int),       intent(out) :: ref_count     !< References.
   integer(c_int)                    :: nup           !< Update rectangles.
   type(atlas_texture_data), pointer :: td            !< The texture.

   call c_f_pointer(tex, td)
   status = int(td%status, c_int)
   format = merge(FORMAT_RGBA32, FORMAT_ALPHA8, td%bpp == ATLAS_RGBA32)
   width = int(td%width, c_int)
   height = int(td%height, c_int)
   tex_id = int(td%tex_id, c_long_long)
   unused_frames = int(td%unused_frames, c_int)
   ref_count = 1_c_int
   nup = int(td%n_updates, c_int)
   endfunction core_texture_state

   function core_texture_pixels(tex, pixels, width, height, channels) result(found)
   !< A texture's pixels (RGBA32 or Alpha8, rows from the top): `.false.` when it has none. B: the atlas texture's.
   type(c_ptr),    intent(in)        :: tex      !< Texture.
   type(c_ptr),    intent(out)       :: pixels   !< Pixels.
   integer(c_int), intent(out)       :: width    !< Width [pixels].
   integer(c_int), intent(out)       :: height   !< Height [pixels].
   integer(c_int), intent(out)       :: channels !< 4 (RGBA) or 1 (alpha).
   logical                           :: found    !< It has pixels.
   type(atlas_texture_data), pointer :: td       !< The texture.

   pixels = c_null_ptr
   width = 0_c_int
   height = 0_c_int
   channels = 0_c_int
   found = .false.
   if (.not. c_associated(tex)) return
   call c_f_pointer(tex, td)
   if (td%unique_id <= 0_int32 .or. .not. allocated(td%pixels)) return
   if (size(td%pixels) == 0) return
   pixels = c_loc_i8(td%pixels)
   width = int(td%width, c_int)
   height = int(td%height, c_int)
   channels = int(td%bpp, c_int)
   found = .true.
   endfunction core_texture_pixels

   subroutine core_texture_rect(tex, k, rect)
   !< A texture's update rectangle `k` (from 0): x, y, w, h [pixels]. B: the atlas texture's `Updates` list.
   type(c_ptr),    intent(in)        :: tex     !< Texture.
   integer(c_int), intent(in)        :: k       !< Rectangle, from 0.
   integer(c_int), intent(out)       :: rect(4) !< x, y, w, h.
   type(atlas_texture_data), pointer :: td      !< The texture.

   call c_f_pointer(tex, td)
   rect = int(td%updates(:, k + 1_c_int), c_int)
   endsubroutine core_texture_rect

   subroutine core_texture_set(tex, tex_id, status)
   !< A texture's renderer id and status, set once the renderer handled its request (`ImTextureStatus_OK`, or
   !< `ImTextureStatus_Destroyed` with id 0). B: the atlas texture's record (`ImTextureData::SetStatus`'s rule).
   type(c_ptr),          intent(in)  :: tex    !< Texture.
   integer(c_long_long), intent(in)  :: tex_id !< The renderer's id.
   integer(c_int),       intent(in)  :: status !< ImTextureStatus.
   type(atlas_texture_data), pointer :: td     !< The texture.

   call c_f_pointer(tex, td)
   td%tex_id = int(tex_id, int64)
   call atlas_texture_set_status(td, int(status, int32))
   endsubroutine core_texture_set

   function core_texture_id(tex) result(tex_id)
   !< A texture's renderer id (`ImTextureData::TexID`): a frame's command with a texture of the core's draws it by this
   !< id. B: the atlas texture's record.
   type(c_ptr), intent(in)           :: tex    !< Texture.
   integer(c_long_long)              :: tex_id !< The renderer's id.
   type(atlas_texture_data), pointer :: td     !< The texture.

   tex_id = 0_c_long_long
   if (.not. c_associated(tex)) return
   call c_f_pointer(tex, td)
   tex_id = int(td%tex_id, c_long_long)
   endfunction core_texture_id

   ! ---- a GPU renderer's back end ---------------------------------------------------------------------------------------
   subroutine core_renderer_backend(on, vtx_offset, max_texture, reset, from_texture, linear, nearest)
   !< A GPU renderer's back end registered in the core (`on`: its name, the back-end flags RendererHasTextures and, with
   !< `vtx_offset`, RendererHasVtxOffset, the texture size limit, the samplers' callbacks), or unregistered, as
   !< imgui_impl_opengl3.cpp's Init and Shutdown. The callbacks are told apart by their addresses (a frame's commands
   !< carry them as RENDER_RESET, RENDER_SAMPLER_FROM_TEXTURE, _LINEAR, _NEAREST); none is called. B:
   !< `ctx%draw_callbacks` (B's lists always use vertex offsets; its atlas always speaks the textures' protocol).
   logical,        intent(in) :: on           !< Register, else unregister.
   logical,        intent(in) :: vtx_offset   !< RendererHasVtxOffset.
   integer(c_int), intent(in) :: max_texture  !< Texture size limit [pixels].
   type(c_funptr), intent(in) :: reset        !< The render state's reset.
   type(c_funptr), intent(in) :: from_texture !< The sampler: each texture's own filter.
   type(c_funptr), intent(in) :: linear       !< The sampler: linear.
   type(c_funptr), intent(in) :: nearest      !< The sampler: nearest.

   if (.not. allocated(cs_ctx)) return
   if (vtx_offset .or. max_texture > 0_c_int) continue ! B: nothing to set
   cs_ctx%draw_callbacks(RENDER_RESET) = on .and. c_associated(reset)
   cs_ctx%draw_callbacks(RENDER_SAMPLER_FROM_TEXTURE) = on .and. c_associated(from_texture)
   cs_ctx%draw_callbacks(RENDER_SAMPLER_LINEAR) = on .and. c_associated(linear)
   cs_ctx%draw_callbacks(RENDER_SAMPLER_NEAREST) = on .and. c_associated(nearest)
   endsubroutine core_renderer_backend

   ! ---- private ---------------------------------------------------------------------------------------------------------
   function texture_of(tex_data, tex_id, tex) result(found)
   !< The pixels of a command's texture: one of the atlas' (`ui_texture_of`, by its record's address), else the
   !< program's by its id (figure_hub_textures' `loop_cpu_texture`, as figure_render_imgui's lookup).
   type(c_ptr),          intent(in)  :: tex_data !< The atlas texture's record, or null.
   integer(c_long_long), intent(in)  :: tex_id   !< Else the texture's id.
   type(render_texture), intent(out) :: tex      !< Its pixels.
   logical                           :: found    !< It has pixels.
   type(c_ptr)                       :: p        !< Pixels.
   integer(c_int)                    :: w, h, ch, smooth !< Size, channels, filter.

   if (c_associated(tex_data)) then
      found = ui_texture_of(tex_data, 0_c_long_long, tex)
      return
   endif
   found = loop_cpu_texture(tex_id, w, h, ch, p, smooth) == 1_c_int
   if (.not. found) return
   found = c_associated(p) .and. w > 0_c_int .and. h > 0_c_int .and. (ch == 1_c_int .or. ch == 4_c_int)
   if (.not. found) return
   tex%width = int(w, int32)
   tex%height = int(h, int32)
   tex%channels = int(ch, int32)
   tex%smooth = smooth /= 0_c_int
   call c_f_pointer(p, tex%pixels, [int(w, int32) * int(h, int32) * int(ch, int32)])
   endfunction texture_of

   subroutine reserve(lst, n)
   !< Room for n commands in a list's arrays (kept when large enough).
   type(render_list), intent(inout) :: lst !< List.
   integer(int32),    intent(in)    :: n   !< Commands.
   integer(int32)                   :: m   !< Capacity.

   if (allocated(lst%kind)) then
      if (size(lst%kind, kind=int32) >= n) return
      deallocate(lst%clip, lst%tex_data, lst%tex_id, lst%vtx_offset, lst%idx_offset, lst%count, lst%kind)
   endif
   m = max(n, 64_int32)
   allocate(lst%clip(4, m), lst%tex_data(m), lst%tex_id(m), lst%vtx_offset(m), lst%idx_offset(m), lst%count(m), &
            lst%kind(m))
   endsubroutine reserve

   function slot_by_order(k) result(t)
   !< The atlas' texture `k` (from 1) by creation: the slot of the `k`-th smallest `UniqueID` held (0: none).
   integer(int32), intent(in) :: k    !< Rank, from 1.
   integer(int32)             :: t    !< Slot.
   integer(int32)             :: j, i, r !< Slots, rank.

   t = 0_int32
   do j = 1_int32, ATLAS_MAX_TEXTURES
      if (cs_ctx%atlas%tex(j)%unique_id <= 0_int32) cycle
      r = 0_int32
      do i = 1_int32, ATLAS_MAX_TEXTURES
         if (cs_ctx%atlas%tex(i)%unique_id <= 0_int32) cycle
         if (cs_ctx%atlas%tex(i)%unique_id <= cs_ctx%atlas%tex(j)%unique_id) r = r + 1_int32
      enddo
      if (r == k) then
         t = j
         return
      endif
   enddo
   endfunction slot_by_order

   function c_loc_i8(a) result(p)
   !< The address of a texture's pixels.
   integer(c_int8_t), intent(in), target :: a(:) !< Pixels.
   type(c_ptr)                           :: p    !< Address.

   p = c_loc(a(1))
   endfunction c_loc_i8
endmodule figure_core_render
