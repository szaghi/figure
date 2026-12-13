!< figure_core_render, what the Fortran path's renderers ask of the core: the frame, the textures' requests, the back end.
module figure_core_render
!< figure_core_render, what the Fortran path's renderers ask of the core: the frame, the textures' requests, the back end.
!<
!< szaghi/figure#15 G3 H9, implementation A (src/paths/core_a/, compiled by the Fortran path's modes only: over Dear
!< ImGui through figure_render_imgui and the "renderer" glue of scripts/gen_bindings.py, with no behaviour of its own).
!< The renderers of the Fortran path (figure_renderer's CPU picture and window frames, figure_render_gl3, the remote
!< server's frames, src/paths/fortran/) read the core's draw data and answer its textures' requests through this module
!< only; implementation B (core/seam/) provides the same names over its own core, each procedure's B counterpart
!< named in its comment:
!<
!< - the frame just rendered (`core_render_frame`: the renderers' `render_frame`, lists in place, the texture lookup set)
!<   and a program's own callback of one of its commands (`core_render_callback`);
!< - the textures' protocol, as Dear ImGui's `ImTextureData` (status WantCreate, WantUpdates, WantDestroy, OK, Destroyed;
!<   format; size; the renderer's id; frames unused; references; update rectangles): the textures listed
!<   (`core_texture_count`, `core_texture_at`), each one's state (`core_texture_state`), pixels (`core_texture_pixels`),
!<   update rectangles (`core_texture_rect`), the renderer's id and the request answered (`core_texture_set`), the id a
!<   command's texture has (`core_texture_id`); a texture is an opaque handle (`type(c_ptr)`, never dereferenced by
!<   the callers), the one a frame's command carries in `tex_data`; the status and format values are
!<   figure_cimgui_enums' `ImTextureStatus_*`, `ImTextureFormat_*`;
!< - a GPU renderer's back end registered and unregistered (`core_renderer_backend`: its flags, its texture size limit,
!<   the samplers' callbacks that a frame's commands carry as RENDER_RESET and RENDER_SAMPLER_*).
!<
!< Main thread only, as the core.
use, intrinsic :: iso_c_binding, only : c_associated, c_funptr, c_int, c_long_long, c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int32
use figure_cimgui, only : igGetDrawData
use figure_cimgui_core, only : figure_ImDrawData_callback, figure_ImDrawData_texture, figure_ImDrawData_textures, &
                               figure_ImTextureData_id, figure_ImTextureData_pixels, figure_ImTextureData_rect,     &
                               figure_ImTextureData_set, figure_ImTextureData_state, figure_renderer_backend
use figure_render, only : render_frame
use figure_render_imgui, only : render_frame_from_imgui

implicit none
private
public :: core_render_frame, core_render_callback
public :: core_texture_count, core_texture_at, core_texture_state, core_texture_pixels, core_texture_rect
public :: core_texture_set, core_texture_id
public :: core_renderer_backend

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

   call render_frame_from_imgui(frame)
   endsubroutine core_render_frame

   subroutine core_render_callback(l, c)
   !< Command `c` of list `l` (from 1) of the frame just rendered, a program's own callback (kind RENDER_CALLBACK):
   !< called with its list and command. A: `ImDrawCmd::UserCallback`. B: nothing (B's commands carry no program
   !< callback).
   integer(int32), intent(in) :: l !< List, from 1.
   integer(int32), intent(in) :: c !< Command, from 1.

   call figure_ImDrawData_callback(igGetDrawData(), int(l - 1_int32, c_int), int(c - 1_int32, c_int))
   endsubroutine core_render_callback

   ! ---- the textures' protocol ------------------------------------------------------------------------------------------
   function core_texture_count(of_frame) result(n)
   !< The core's textures: with `of_frame`, those the frame just rendered lists (`ImDrawData::Textures`; every texture
   !< when there is no frame), else every texture the core holds (`PlatformIO.Textures`). A: the same list after
   !< `ImGui::Render`. B: the atlas' textures (`ctx%atlas`).
   logical, intent(in) :: of_frame !< The frame's list, else the core's.
   integer(c_int)      :: n        !< Textures.

   if (of_frame) then
      n = figure_ImDrawData_textures(igGetDrawData())
   else
      n = figure_ImDrawData_textures(c_null_ptr)
   endif
   endfunction core_texture_count

   function core_texture_at(k, of_frame) result(tex)
   !< Texture `k` (from 0) of `core_texture_count`'s list. A: `ImTextureData*`. B: the atlas texture's record (the
   !< address a frame's command carries in `tex_data`).
   integer(c_int), intent(in) :: k        !< Texture, from 0.
   logical,        intent(in) :: of_frame !< The frame's list, else the core's.
   type(c_ptr)                :: tex      !< Texture.

   if (of_frame) then
      tex = figure_ImDrawData_texture(igGetDrawData(), k)
   else
      tex = figure_ImDrawData_texture(c_null_ptr, k)
   endif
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

   nup = figure_ImTextureData_state(tex, status, format, width, height, tex_id, unused_frames, ref_count)
   endfunction core_texture_state

   function core_texture_pixels(tex, pixels, width, height, channels) result(found)
   !< A texture's pixels (RGBA32 or Alpha8, rows from the top): `.false.` when it has none. B: the atlas texture's.
   type(c_ptr),    intent(in)  :: tex      !< Texture.
   type(c_ptr),    intent(out) :: pixels   !< Pixels.
   integer(c_int), intent(out) :: width    !< Width [pixels].
   integer(c_int), intent(out) :: height   !< Height [pixels].
   integer(c_int), intent(out) :: channels !< 4 (RGBA) or 1 (alpha).
   logical                     :: found    !< It has pixels.

   found = figure_ImTextureData_pixels(tex, pixels, width, height, channels) == 1_c_int
   endfunction core_texture_pixels

   subroutine core_texture_rect(tex, k, rect)
   !< A texture's update rectangle `k` (from 0): x, y, w, h [pixels]. B: the atlas texture's `Updates` list.
   type(c_ptr),    intent(in)  :: tex     !< Texture.
   integer(c_int), intent(in)  :: k       !< Rectangle, from 0.
   integer(c_int), intent(out) :: rect(4) !< x, y, w, h.

   call figure_ImTextureData_rect(tex, k, rect)
   endsubroutine core_texture_rect

   subroutine core_texture_set(tex, tex_id, status)
   !< A texture's renderer id and status, set once the renderer handled its request (`ImTextureStatus_OK`, or
   !< `ImTextureStatus_Destroyed` with id 0). B: the atlas texture's record.
   type(c_ptr),          intent(in) :: tex    !< Texture.
   integer(c_long_long), intent(in) :: tex_id !< The renderer's id.
   integer(c_int),       intent(in) :: status !< ImTextureStatus.

   call figure_ImTextureData_set(tex, tex_id, status)
   endsubroutine core_texture_set

   function core_texture_id(tex) result(tex_id)
   !< A texture's renderer id (`ImTextureData::TexID`): a frame's command with a texture of the core's draws it by this
   !< id. B: the atlas texture's record.
   type(c_ptr), intent(in) :: tex    !< Texture.
   integer(c_long_long)    :: tex_id !< The renderer's id.

   tex_id = 0_c_long_long
   if (c_associated(tex)) tex_id = figure_ImTextureData_id(tex)
   endfunction core_texture_id

   ! ---- a GPU renderer's back end ---------------------------------------------------------------------------------------
   subroutine core_renderer_backend(on, vtx_offset, max_texture, reset, from_texture, linear, nearest)
   !< A GPU renderer's back end registered in the core (`on`: its name, the back-end flags RendererHasTextures and, with
   !< `vtx_offset`, RendererHasVtxOffset, the texture size limit, the samplers' callbacks), or unregistered, as
   !< imgui_impl_opengl3.cpp's Init and Shutdown. The callbacks are told apart by their addresses (a frame's commands
   !< carry them as RENDER_RESET, RENDER_SAMPLER_FROM_TEXTURE, _LINEAR, _NEAREST); none is called. B: the context io's
   !< back-end flags and `ctx%draw_callbacks`.
   logical,        intent(in) :: on           !< Register, else unregister.
   logical,        intent(in) :: vtx_offset   !< RendererHasVtxOffset.
   integer(c_int), intent(in) :: max_texture  !< Texture size limit [pixels].
   type(c_funptr), intent(in) :: reset        !< The render state's reset.
   type(c_funptr), intent(in) :: from_texture !< The sampler: each texture's own filter.
   type(c_funptr), intent(in) :: linear       !< The sampler: linear.
   type(c_funptr), intent(in) :: nearest      !< The sampler: nearest.

   call figure_renderer_backend(merge(1_c_int, 0_c_int, on), merge(1_c_int, 0_c_int, vtx_offset), max_texture, reset, &
                                from_texture, linear, nearest)
   endsubroutine core_renderer_backend
endmodule figure_core_render
