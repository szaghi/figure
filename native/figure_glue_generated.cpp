// FIGURE generated glue (scripts/gen_bindings.py: do not edit).
//
// C wrappers of the cimgui/cimplot/cimplot3d functions that pass structs by value, which Fortran cannot call directly:
// `figure_<name>` takes each such struct by pointer and returns a struct result through `res`. Every wrapper
// is noexcept: Dear ImGui and ImPlot do not throw, and an exception must not unwind through Fortran frames,
// so one would terminate the program. Also: the size of each struct Fortran mirrors (checked by
// src/tests/figure_test_layout.F90) and the C++ defaults of ImPlotSpec. Three files, one per part a program may
// link alone: figure_glue_generated.cpp (Dear ImGui), figure_glue_generated_plot.cpp (ImPlot, ImPlot3D),
// figure_glue_generated_layout.cpp (the plot mirrors' sizes and the spec defaults: no ImPlot function).
// Same includes, in the same order, as cimgui.cpp: cimgui.h's internal section needs the internal headers.
#include "imgui.h"
#include "imgui_internal.h"
#include "cimgui.h"

#include <cstddef>
#include <cstring>

extern "C" {

bool figure_igColorButton(const char* desc_id, const ImVec4_c* col, ImGuiColorEditFlags flags, const ImVec2_c size) noexcept { return igColorButton(desc_id, *col, flags, size); }
ImU32 figure_igColorConvertFloat4ToU32(const ImVec4_c* in) noexcept { return igColorConvertFloat4ToU32(*in); }
void figure_igColorConvertU32ToFloat4(ImU32 in, ImVec4_c* res) noexcept { *res = igColorConvertU32ToFloat4(in); }
ImU32 figure_igGetColorU32_Vec4(const ImVec4_c* col) noexcept { return igGetColorU32_Vec4(*col); }
void figure_igImage(const ImTextureRef_c* tex_ref, const ImVec2_c image_size, const ImVec2_c uv0, const ImVec2_c uv1) noexcept { igImage(*tex_ref, image_size, uv0, uv1); }
bool figure_igImageButton(const char* str_id, const ImTextureRef_c* tex_ref, const ImVec2_c image_size, const ImVec2_c uv0, const ImVec2_c uv1, const ImVec4_c* bg_col, const ImVec4_c* tint_col) noexcept { return igImageButton(str_id, *tex_ref, image_size, uv0, uv1, *bg_col, *tint_col); }
void figure_igImageWithBg(const ImTextureRef_c* tex_ref, const ImVec2_c image_size, const ImVec2_c uv0, const ImVec2_c uv1, const ImVec4_c* bg_col, const ImVec4_c* tint_col) noexcept { igImageWithBg(*tex_ref, image_size, uv0, uv1, *bg_col, *tint_col); }
void figure_igPushStyleColor_Vec4(ImGuiCol idx, const ImVec4_c* col) noexcept { igPushStyleColor_Vec4(idx, *col); }
bool figure_igButtonBehavior(const ImRect_c* bb, ImGuiID id, bool* out_hovered, bool* out_held, ImGuiButtonFlags flags) noexcept { return igButtonBehavior(*bb, id, out_hovered, out_held, flags); }
bool figure_igIsClippedEx(const ImRect_c* bb, ImGuiID id) noexcept { return igIsClippedEx(*bb, id); }
bool figure_igItemAdd(const ImRect_c* bb, ImGuiID id, const ImRect* nav_bb, ImGuiItemFlags extra_flags) noexcept { return igItemAdd(*bb, id, nav_bb, extra_flags); }
bool figure_igItemHoverable(const ImRect_c* bb, ImGuiID id, ImGuiItemFlags item_flags) noexcept { return igItemHoverable(*bb, id, item_flags); }
void figure_igItemSize_Rect(const ImRect_c* bb, float text_baseline_y) noexcept { igItemSize_Rect(*bb, text_baseline_y); }
bool figure_igSplitterBehavior(const ImRect_c* bb, ImGuiID id, ImGuiAxis axis, float* size1, float* size2, float min_size1, float min_size2, float hover_extend, float hover_visibility_delay, ImU32 bg_col) noexcept { return igSplitterBehavior(*bb, id, axis, size1, size2, min_size1, min_size2, hover_extend, hover_visibility_delay, bg_col); }
void figure_ImDrawList_AddImage(ImDrawList* self, const ImTextureRef_c* tex_ref, const ImVec2_c p_min, const ImVec2_c p_max, const ImVec2_c uv_min, const ImVec2_c uv_max, ImU32 col) noexcept { ImDrawList_AddImage(self, *tex_ref, p_min, p_max, uv_min, uv_max, col); }
void figure_ImDrawList_PushTexture(ImDrawList* self, const ImTextureRef_c* tex_ref) noexcept { ImDrawList_PushTexture(self, *tex_ref); }

size_t figure_sizeof_ImVec4_c(void) noexcept { return sizeof(ImVec4_c); }
size_t figure_sizeof_ImTextureRef_c(void) noexcept { return sizeof(ImTextureRef_c); }
size_t figure_sizeof_ImRect_c(void) noexcept { return sizeof(ImRect_c); }

// figure_core's draw list (szaghi/figure#15 P8): a batch of n_vtx vertices (ImDrawVert's layout) and n_idx indices
// (0-based in the batch) appended to an ImDrawList as one primitive (PrimReserve: a new command when the 16-bit
// indices would wrap; with new_cmd, a batch the Fortran list opened where PrimReserve would have started a command,
// that command started first, as PrimReserve starts it, even when the batch, its culled room given back, would fit:
// szaghi/figure#16 S2), and the state its primitives read: _FringeScale, the white pixel's and the anti-aliased line
// textures' UVs (n_lines of them, u0 u1 v 1/thickness), the list's flags.
void figure_ImDrawList_append(ImDrawList* dl, const ImDrawVert* vtx, int n_vtx, const int* idx, int n_idx,
                              int new_cmd) noexcept {
   if (new_cmd && sizeof(ImDrawIdx) == 2 && (dl->Flags & ImDrawFlags_UseVtxOffset)) {
      dl->_CmdHeader.VtxOffset = dl->VtxBuffer.Size;
      dl->_OnChangedVtxOffset();
   }
   if (n_vtx <= 0 || n_idx <= 0) return;
   dl->PrimReserve(n_idx, n_vtx);
   const unsigned int base = dl->_VtxCurrentIdx;
   std::memcpy(dl->_VtxWritePtr, vtx, sizeof(ImDrawVert) * (size_t)n_vtx);
   for (int k = 0; k < n_idx; k++) dl->_IdxWritePtr[k] = (ImDrawIdx)(base + (unsigned int)idx[k]);
   dl->_VtxWritePtr += n_vtx;
   dl->_IdxWritePtr += n_idx;
   dl->_VtxCurrentIdx += (unsigned int)n_vtx;
}
int figure_ImDrawList_shared(const ImDrawList* dl, float* fringe_scale, ImVec2_c* uv_white, ImVec4_c* uv_lines,
                             int n_lines, int* flags) noexcept {
   const int n = IM_DRAWLIST_TEX_LINES_WIDTH_MAX + 1 + IM_DRAWLIST_TEX_LINES_DETAILED_WIDTH_COUNT;
   *fringe_scale = dl->_FringeScale;
   *uv_white = ImVec2_c{dl->_Data->TexUvWhitePixel.x, dl->_Data->TexUvWhitePixel.y};
   *flags = dl->Flags;
   if (dl->_Data->TexUvLines == NULL) return 0;
   for (int k = 0; k < n && k < n_lines; k++) {
      const ImVec4 u = dl->_Data->TexUvLines[k];
      uv_lines[k] = ImVec4_c{u.x, u.y, u.z, u.w};
   }
   return n;
}

// figure_core's runs written in place (szaghi/figure#16 D2, the plot items' primitives): PrimReserve(n_idx, n_vtx),
// then the write cursors and _VtxCurrentIdx moved past the room, as if written; the caller writes the vertices and
// their 16-bit indices (absolute in the draw command, from *base) itself, into the list's buffers (*vtx, *idx: the
// whole of them, sizes included; a reservation may move them). The unreservation is PrimUnreserve with the cursors
// and _VtxCurrentIdx moved back: the end of the last room given back, unwritten.
static_assert(sizeof(ImDrawIdx) == 2, "figure_core's runs write 16-bit indices");
void figure_ImDrawList_reserve(ImDrawList* dl, int n_vtx, int n_idx, int* base, ImDrawVert** vtx, int* vtx_size,
                               ImDrawIdx** idx, int* idx_size) noexcept {
   dl->PrimReserve(n_idx, n_vtx);
   *base = (int)dl->_VtxCurrentIdx;
   dl->_VtxCurrentIdx += (unsigned int)n_vtx;
   dl->_VtxWritePtr = dl->VtxBuffer.Data + dl->VtxBuffer.Size;
   dl->_IdxWritePtr = dl->IdxBuffer.Data + dl->IdxBuffer.Size;
   *vtx = dl->VtxBuffer.Data, *vtx_size = dl->VtxBuffer.Size;
   *idx = dl->IdxBuffer.Data, *idx_size = dl->IdxBuffer.Size;
}
void figure_ImDrawList_unreserve(ImDrawList* dl, int n_vtx, int n_idx) noexcept {
   dl->PrimUnreserve(n_idx, n_vtx);
   dl->_VtxCurrentIdx -= (unsigned int)n_vtx;
   dl->_VtxWritePtr = dl->VtxBuffer.Data + dl->VtxBuffer.Size;
   dl->_IdxWritePtr = dl->IdxBuffer.Data + dl->IdxBuffer.Size;
}

// The input state the plot frame reads (#15 P10 step 8: ImPlot's UpdateInput) that no C API function gives: the
// frame's mouse delta (mouse[0:2]), the wheel (mouse[2], horizontal mouse[3]), the squared distance each button has
// travelled since its click (mouse[4:9], MouseDragMaxDistanceSqr), the key mods (state[0], io.KeyMods) and whether a
// drag and drop is active (state[1], g.DragDropActive).
void figure_io_input(float* mouse, int* state) noexcept {
   const ImGuiIO& io = ImGui::GetIO();
   mouse[0] = io.MouseDelta.x, mouse[1] = io.MouseDelta.y, mouse[2] = io.MouseWheel, mouse[3] = io.MouseWheelH;
   for (int k = 0; k < 5; k++) mouse[4 + k] = io.MouseDragMaxDistanceSqr[k];
   state[0] = (int)io.KeyMods;
   state[1] = GImGui->DragDropActive ? 1 : 0;
}

// The canvas's input (#15 G3, figure_canvas_layer's drag) that no C API function gives: where each mouse button was
// last pressed (io.MouseClickedPos, pos[2k], pos[2k + 1] for button k, 5 buttons).
void figure_io_clicked_pos(float* pos) noexcept {
   const ImGuiIO& io = ImGui::GetIO();
   for (int k = 0; k < 5; k++) pos[2 * k] = io.MouseClickedPos[k].x, pos[2 * k + 1] = io.MouseClickedPos[k].y;
}

// The scope record's access to Dear ImGui's context (#15 G3, figure_core_scope) that no C API function gives: whether a
// frame is open (g.WithinFrameScope); the error recovery set up at a frame's begin (io.ConfigErrorRecovery on, its
// assertions as `enable_assert`, no tooltip, no debug log; g.ErrorCallback the record's, no user data); and its
// assertions switched (io.ConfigErrorRecoveryEnableAssert = enable), the previous value returned.
int figure_scope_in_frame(void) noexcept {
   const ImGuiContext* g = ImGui::GetCurrentContext();
   return g != NULL && g->WithinFrameScope ? 1 : 0;
}
void figure_scope_errors(int enable_assert, ImGuiErrorCallback callback) noexcept {
   ImGuiIO& io = ImGui::GetIO();
   io.ConfigErrorRecovery = true;
   io.ConfigErrorRecoveryEnableAssert = enable_assert != 0;
   io.ConfigErrorRecoveryEnableTooltip = false;
   io.ConfigErrorRecoveryEnableDebugLog = false;
   GImGui->ErrorCallback = callback;
   GImGui->ErrorCallbackUserData = NULL;
}
int figure_scope_asserts(int enable) noexcept {
   ImGuiIO& io = ImGui::GetIO();
   const int was = io.ConfigErrorRecoveryEnableAssert ? 1 : 0;
   io.ConfigErrorRecoveryEnableAssert = enable != 0;
   return was;
}

// The application layer's access to Dear ImGui's context (#15 G3, figure_core_app) that no C API function gives: the
// popup open at the root of the popup stack (g.OpenPopupStack[0].PopupId; 0 when none is open), and the test engine's
// item information of the last item (IMGUI_TEST_ENGINE_ITEM_INFO: its label and status, as a widget of Dear ImGui's
// gives it; FIGURE's figure_items records it when items are recorded).
int figure_app_root_popup(unsigned int* id) noexcept {
   const ImGuiContext& g = *GImGui;
   *id = g.OpenPopupStack.empty() ? 0u : g.OpenPopupStack[0].PopupId;
   return g.OpenPopupStack.empty() ? 0 : 1;
}
void figure_app_item_info(unsigned int id, const char* label) noexcept {
   ImGuiContext& g = *GImGui;
   (void)g;
   IMGUI_TEST_ENGINE_ITEM_INFO(id, label, g.LastItemData.StatusFlags);
}

// A sampler callback of the platform io added to a list (#15 G3: figure_core's core_texture_sampling, on the list it
// draws on): from_texture not 0, DrawCallback_SetSamplerFromTex (the texture's own filter), else
// DrawCallback_ResetRenderState; nothing when the renderer registered none.
void figure_ImDrawList_sampler(ImDrawList* dl, int from_texture) noexcept {
   const ImGuiPlatformIO& pio = ImGui::GetPlatformIO();
   const ImDrawCallback cb = from_texture ? pio.DrawCallback_SetSamplerFromTex : pio.DrawCallback_ResetRenderState;
   if (cb != NULL) dl->AddCallback(cb, NULL);
}

// The draw data as a renderer reads them (#15 P9: the Fortran path's renderers, through figure_render_imgui): the
// lists (-1: no valid data) and the view (display position, size, framebuffer scale), each list's buffers, each
// command (clip rectangle, texture, offsets and count; the result: 0 a draw, 1-4 the sampler callbacks reset, from the
// texture, linear, nearest, 5 a program's own callback), and the pixels of Dear ImGui's own textures.
int figure_ImDrawData_get(const ImDrawData* dd, float* view) noexcept {
   if (dd == NULL || !dd->Valid) return -1;
   view[0] = dd->DisplayPos.x, view[1] = dd->DisplayPos.y, view[2] = dd->DisplaySize.x, view[3] = dd->DisplaySize.y;
   view[4] = dd->FramebufferScale.x, view[5] = dd->FramebufferScale.y;
   return dd->CmdLists.Size;
}
void figure_ImDrawData_list(const ImDrawData* dd, int l, const ImDrawVert** vtx, int* n_vtx, const ImDrawIdx** idx,
                            int* n_idx, int* n_cmd) noexcept {
   const ImDrawList* dl = dd->CmdLists[l];
   *vtx = dl->VtxBuffer.Data, *n_vtx = dl->VtxBuffer.Size;
   *idx = dl->IdxBuffer.Data, *n_idx = dl->IdxBuffer.Size;
   *n_cmd = dl->CmdBuffer.Size;
}
int figure_ImDrawData_cmd(const ImDrawData* dd, int l, int c, float* clip, const void** tex_data,
                          unsigned long long* tex_id, unsigned int* offsets) noexcept {
   const ImDrawCmd& cmd = dd->CmdLists[l]->CmdBuffer[c];
   clip[0] = cmd.ClipRect.x, clip[1] = cmd.ClipRect.y, clip[2] = cmd.ClipRect.z, clip[3] = cmd.ClipRect.w;
   *tex_data = cmd.TexRef._TexData;
   *tex_id = (unsigned long long)cmd.TexRef._TexID;
   offsets[0] = cmd.VtxOffset, offsets[1] = cmd.IdxOffset, offsets[2] = cmd.ElemCount;
   if (cmd.UserCallback == NULL) return 0;
   const ImGuiPlatformIO& pio = ImGui::GetPlatformIO();
   if (cmd.UserCallback == pio.DrawCallback_ResetRenderState) return 1;
   if (cmd.UserCallback == pio.DrawCallback_SetSamplerFromTex) return 2;
   if (cmd.UserCallback == pio.DrawCallback_SetSamplerLinear) return 3;
   if (cmd.UserCallback == pio.DrawCallback_SetSamplerNearest) return 4;
   return 5;
}
int figure_ImTextureData_pixels(const void* tex_data, const unsigned char** pixels, int* width, int* height,
                                int* channels) noexcept {
   const ImTextureData* td = (const ImTextureData*)tex_data;
   if (td == NULL || td->Pixels == NULL) return 0;
   if (td->Format != ImTextureFormat_RGBA32 && td->Format != ImTextureFormat_Alpha8) return 0;
   *pixels = td->Pixels, *width = td->Width, *height = td->Height;
   *channels = td->Format == ImTextureFormat_Alpha8 ? 1 : 4;
   return 1;
}

// The renderer back end's side of Dear ImGui (#15 P9: the Fortran path's OpenGL 3 renderer, figure_render_gl3): what
// imgui_impl_opengl3.cpp's Init sets (on 1: the back end's name, the flags RendererHasTextures and, with vtx_offset,
// RendererHasVtxOffset, the texture size limit, the samplers' callbacks) and its Shutdown clears (on 0); the textures
// a frame asks for (ImDrawData::Textures; with no draw data the platform's, at shutdown), each one's state and update
// rectangles, its GL name and status set once handled; a program's own callback called with its list and command.
void figure_renderer_backend(int on, int vtx_offset, int max_texture, ImDrawCallback reset, ImDrawCallback from_tex,
                             ImDrawCallback linear, ImDrawCallback nearest) noexcept {
   ImGuiIO& io = ImGui::GetIO();
   ImGuiPlatformIO& pio = ImGui::GetPlatformIO();
   if (on) {
      io.BackendRendererName = "figure_render_gl3";
      if (vtx_offset) io.BackendFlags |= ImGuiBackendFlags_RendererHasVtxOffset;
      io.BackendFlags |= ImGuiBackendFlags_RendererHasTextures;
      pio.Renderer_TextureMaxWidth = pio.Renderer_TextureMaxHeight = max_texture;
      pio.DrawCallback_ResetRenderState = reset;
      pio.DrawCallback_SetSamplerLinear = linear;
      pio.DrawCallback_SetSamplerNearest = nearest;
      pio.DrawCallback_SetSamplerFromTex = from_tex;
   } else {
      io.BackendRendererName = NULL;
      io.BackendRendererUserData = NULL;
      io.BackendFlags &= ~(ImGuiBackendFlags_RendererHasVtxOffset | ImGuiBackendFlags_RendererHasTextures |
                           ImGuiBackendFlags_RendererHasViewports);
      pio.ClearRendererHandlers();
   }
}
int figure_ImDrawData_textures(const ImDrawData* dd) noexcept {
   if (dd == NULL) return ImGui::GetPlatformIO().Textures.Size;
   return dd->Textures != NULL ? dd->Textures->Size : 0;
}
void* figure_ImDrawData_texture(const ImDrawData* dd, int k) noexcept {
   return dd == NULL ? ImGui::GetPlatformIO().Textures[k] : (*dd->Textures)[k];
}
int figure_ImTextureData_state(const void* tex_data, int* status, int* format, int* width, int* height,
                               unsigned long long* tex_id, int* unused_frames, int* ref_count) noexcept {
   const ImTextureData* td = (const ImTextureData*)tex_data;
   *status = td->Status, *format = td->Format, *width = td->Width, *height = td->Height;
   *tex_id = (unsigned long long)td->TexID, *unused_frames = td->UnusedFrames, *ref_count = td->RefCount;
   return td->Updates.Size;
}
void figure_ImTextureData_rect(const void* tex_data, int k, int* rect) noexcept {
   const ImTextureRect& r = ((const ImTextureData*)tex_data)->Updates[k];
   rect[0] = r.x, rect[1] = r.y, rect[2] = r.w, rect[3] = r.h;
}
void figure_ImTextureData_set(void* tex_data, unsigned long long tex_id, int status) noexcept {
   ImTextureData* td = (ImTextureData*)tex_data;
   td->SetTexID((ImTextureID)tex_id);
   td->SetStatus((ImTextureStatus)status);
}
unsigned long long figure_ImTextureData_id(const void* tex_data) noexcept {
   return (unsigned long long)((const ImTextureData*)tex_data)->TexID;
}
void figure_ImDrawData_callback(const ImDrawData* dd, int l, int c) noexcept {
   const ImDrawList* dl = dd->CmdLists[l];
   const ImDrawCmd* cmd = &dl->CmdBuffer[c];
   if (cmd->UserCallback != NULL) cmd->UserCallback(dl, cmd);
}

// H4 text (#15 G3 H4, figure_core_widgets' core_input_text_multiline_owned): a multi-line field's resize callback in
// Fortran reads its arguments (the event, BufSize, BufTextLen; the result: UserData) and gives back the buffer, grown,
// and its size (Buf, BufSize), so that ImGuiInputTextCallbackData's layout (bools, ImWchar) is never mirrored; a text
// set while its field is edited is reloaded, the selection and the undo history kept (the hub's text buffers).
void* figure_input_text_resize_args(const ImGuiInputTextCallbackData* d, int* event, int* buf_size,
                                    int* text_len) noexcept {
   *event = d->EventFlag, *buf_size = d->BufSize, *text_len = d->BufTextLen;
   return d->UserData;
}
void figure_input_text_resized(ImGuiInputTextCallbackData* d, char* buf, int buf_size) noexcept {
   d->Buf = buf;
   d->BufSize = buf_size;
}
void figure_input_text_reload(unsigned int id) noexcept {
   if (ImGuiInputTextState* s = ImGui::GetInputTextState(id)) s->ReloadUserBufAndKeepSelection();
}

// H4 frame (#15 G3): figure_core_frame, FIGURE's title bar and notifications. The bar opened first in the frame at
// its height (the hub's frame_bar_begin: Dear ImGui's main menu bar, or, taller, its side bar with the menu bar's
// offset and padding so that the menus stay centred, the NoSavedSettings flag cleared as BeginMainMenuBar clears it);
// a window's size limits (SetNextWindowSizeConstraints without a callback); the largest alpha of the current window's
// vertices (the notifications' fade, as the hub measures it).
int figure_main_menu_bar_begin(float h) noexcept {
   const float menu = ImGui::GetFrameHeight();
   if (h <= menu) return ImGui::BeginMainMenuBar() ? 1 : 0;
   ImGuiContext& g = *ImGui::GetCurrentContext();
   ImGuiViewportP* vp = (ImGuiViewportP*)(void*)ImGui::GetMainViewport();
   ImGui::SetCurrentViewport(NULL, vp);
   const float extra = ImFloor(0.5f * (h - menu));
   g.NextWindowData.MenuBarOffsetMinVal =
      ImVec2(g.Style.DisplaySafeAreaPadding.x, ImMax(g.Style.DisplaySafeAreaPadding.y - g.Style.FramePadding.y, 0.0f) + extra);
   const float pad = ImMax(0.0f, 0.5f * (h - g.NextWindowData.MenuBarOffsetMinVal.y - g.FontSize));
   ImGui::PushStyleVar(ImGuiStyleVar_FramePadding, ImVec2(g.Style.FramePadding.x, pad));
   const bool open = ImGui::BeginViewportSideBar("##MainMenuBar", vp, ImGuiDir_Up, h,
                                                 ImGuiWindowFlags_NoScrollbar | ImGuiWindowFlags_NoSavedSettings |
                                                    ImGuiWindowFlags_MenuBar);
   ImGui::PopStyleVar();
   g.NextWindowData.MenuBarOffsetMinVal = ImVec2(0.0f, 0.0f);
   if (!open) {
      ImGui::End();
      return 0;
   }
   g.CurrentWindow->Flags &= ~ImGuiWindowFlags_NoSavedSettings;
   ImGui::BeginMenuBar();
   return 1;
}
void figure_next_window_size_constraints(float min_w, float min_h, float max_w, float max_h) noexcept {
   ImGui::SetNextWindowSizeConstraints(ImVec2(min_w, min_h), ImVec2(max_w, max_h));
}
int figure_window_max_vertex_alpha(void) noexcept {
   unsigned int top = 0;
   for (const ImDrawVert& v : ImGui::GetWindowDrawList()->VtxBuffer) top = ImMax(top, (v.col >> IM_COL32_A_SHIFT) & 0xFFu);
   return (int)top;
}

// H4 loop (#15 G3): figure_core_loop, the headless frame loop.
// What the loop sets in Dear ImGui's context that no C API function gives: a new context's io (create_contexts: keyboard
// navigation and docking on, no ini file, the dark colours) and its base font size; the display's size, the frame's
// time and Dear ImGui's own cursor; a headless back end's flags (RendererHasTextures, RendererHasVtxOffset); the
// platform's functions of a headless loop (the clipboard's two, the links' opener, the four samplers' callbacks); the
// view the pictures read (DisplaySize, DisplayFramebufferScale); the input events queued and not yet handled
// (InputEventsQueue.Size, 0 without a context); the textures' requests acknowledged without a GPU, as a back end would
// (an atlas page's id: its UniqueID with the top bit set, never a user texture's).
void figure_loop_io_defaults(void) noexcept {
   ImGuiIO& io = ImGui::GetIO();
   io.ConfigFlags |= ImGuiConfigFlags_NavEnableKeyboard | ImGuiConfigFlags_DockingEnable;
   io.IniFilename = NULL;
   ImGui::StyleColorsDark();
}
void figure_loop_font_size_base(float size) noexcept { ImGui::GetStyle().FontSizeBase = size; }
void figure_loop_io_display_size(float width, float height) noexcept {
   ImGui::GetIO().DisplaySize = ImVec2(width, height);
}
void figure_loop_io_backend_headless(void) noexcept {
   ImGui::GetIO().BackendFlags |= ImGuiBackendFlags_RendererHasTextures | ImGuiBackendFlags_RendererHasVtxOffset;
}
void figure_loop_io_delta_time(float dt) noexcept { ImGui::GetIO().DeltaTime = dt; }
void figure_loop_io_mouse_draw_cursor(int on) noexcept { ImGui::GetIO().MouseDrawCursor = on != 0; }
void figure_loop_io_view(float* view) noexcept {
   const ImGuiIO& io = ImGui::GetIO();
   view[0] = io.DisplaySize.x, view[1] = io.DisplaySize.y;
   view[2] = io.DisplayFramebufferScale.x, view[3] = io.DisplayFramebufferScale.y;
}
int figure_loop_io_queued(void) noexcept {
   const ImGuiContext* g = ImGui::GetCurrentContext();
   return g != NULL ? g->InputEventsQueue.Size : 0;
}
void figure_loop_platform(void (*set_clipboard)(ImGuiContext*, const char*), const char* (*get_clipboard)(ImGuiContext*),
                          bool (*open_in_shell)(ImGuiContext*, const char*), ImDrawCallback from_texture,
                          ImDrawCallback reset, ImDrawCallback linear, ImDrawCallback nearest) noexcept {
   ImGuiPlatformIO& pio = ImGui::GetPlatformIO();
   pio.Platform_SetClipboardTextFn = set_clipboard;
   pio.Platform_GetClipboardTextFn = get_clipboard;
   pio.Platform_OpenInShellFn = open_in_shell;
   pio.DrawCallback_SetSamplerFromTex = from_texture;
   pio.DrawCallback_ResetRenderState = reset;
   pio.DrawCallback_SetSamplerLinear = linear;
   pio.DrawCallback_SetSamplerNearest = nearest;
}
void figure_loop_textures_ack(void) noexcept {
   for (ImTextureData* t : ImGui::GetPlatformIO().Textures) {
      if (t->Status == ImTextureStatus_WantCreate || t->Status == ImTextureStatus_WantUpdates) {
         t->SetTexID((ImTextureID)(0x8000000000000000ull | (unsigned int)t->UniqueID));
         t->SetStatus(ImTextureStatus_OK);
      } else if (t->Status == ImTextureStatus_WantDestroy) {
         t->SetTexID(ImTextureID_Invalid);
         t->SetStatus(ImTextureStatus_Destroyed);
      }
   }
}

// H5 window (#15 G3): figure_core_loop, the window loop: Dear ImGui's SDL3 back end, the window's io and style.
// Dear ImGui's SDL3 platform back end over the window and the GL context the Fortran loop made (InitForOpenGL: the
// clipboard, the IME, the links' opener, the cursors; ProcessEvent, true when the back end used the event; NewFrame;
// Shutdown); the links' opener replaced by the loop's after the back end's; the frame buffer's scale a capture sets
// from the window; the style scaled to the display's content scale (ScaleAllSizes, FontScaleDpi). The back end's
// header declares C++ functions: included outside the C block.
} // extern "C"
#include "imgui_impl_sdl3.h"
extern "C" {
int figure_loop_sdl3_init(void* window, void* gl) noexcept {
   return ImGui_ImplSDL3_InitForOpenGL(static_cast<SDL_Window*>(window), gl) ? 1 : 0;
}
int figure_loop_sdl3_event(const void* event) noexcept {
   return ImGui_ImplSDL3_ProcessEvent(static_cast<const SDL_Event*>(event)) ? 1 : 0;
}
void figure_loop_sdl3_new_frame(void) noexcept { ImGui_ImplSDL3_NewFrame(); }
void figure_loop_sdl3_shutdown(void) noexcept { ImGui_ImplSDL3_Shutdown(); }
void figure_loop_open_in_shell(bool (*open_in_shell)(ImGuiContext*, const char*)) noexcept {
   ImGui::GetPlatformIO().Platform_OpenInShellFn = open_in_shell;
}
void figure_loop_io_framebuffer_scale(float sx, float sy) noexcept {
   ImGui::GetIO().DisplayFramebufferScale = ImVec2(sx, sy);
}
void figure_loop_style_scale_dpi(float scale) noexcept {
   ImGuiStyle& style = ImGui::GetStyle();
   style.ScaleAllSizes(scale);
   style.FontScaleDpi = scale;
}

// H6 remote (#15 G3): figure_core_loop, the remote loop: its io back end.
// A remote loop's back end: a headless one's flags (the server answers the textures' requests and sends them; draw
// lists over 65536 vertices in ranges) and the platform's name the page shows, "figure_remote".
void figure_loop_io_backend_remote(void) noexcept {
   ImGuiIO& io = ImGui::GetIO();
   io.BackendFlags |= ImGuiBackendFlags_RendererHasTextures | ImGuiBackendFlags_RendererHasVtxOffset;
   io.BackendPlatformName = "figure_remote";
}

} // extern "C"
