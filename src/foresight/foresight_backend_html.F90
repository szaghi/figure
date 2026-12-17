!< foresight_backend_html, interactive HTML output device.
module foresight_backend_html
!< foresight_backend_html, interactive HTML output device.
!<
!< A self-contained HTML page: the SVG document of `backend_svg` inline, followed by the embedded viewer script
!< (zoom, pan, gnuplot-like hotkeys). No external resources: the page works from a local file.
use foresight_backend_svg, only : backend_svg
use foresight_format, only : int_str, xml_escape
use foresight_viewer_js, only : write_viewer_js
use penf, only : I4P, I8P, R8P

implicit none
private
public :: backend_html

type, extends(backend_svg) :: backend_html
   !< Interactive HTML output device.
   character(len=:), allocatable :: title           !< Page title, empty for the default.
   character(len=:), allocatable :: caption         !< Caption under the plot, an HTML fragment (`set terminal html
                                                    !< caption`), empty for none.
   integer(I4P)                  :: refresh = 0_I4P !< Page reload period [s], 0 for none (live monitoring).
   contains
      procedure, pass(self) :: begin_page
      procedure, pass(self) :: end_page
      procedure, pass(self) :: wants_scene !< 3D scenes written, for the viewer's mouse rotation.
      procedure, pass(self) :: scene       !< A 3D view's scene, in the panel's metadata.
endtype backend_html

contains
   subroutine begin_page(self, file, width, height, font_size)
   !< Open the output `file`: HTML head, then the inline SVG root of `width` x `height` px.
   class(backend_html), intent(inout) :: self      !< Device.
   character(len=*),    intent(in)    :: file      !< Output file.
   real(R8P),           intent(in)    :: width     !< Page width [px].
   real(R8P),           intent(in)    :: height    !< Page height [px].
   real(R8P),           intent(in)    :: font_size !< Default font size [px].
   character(len=:), allocatable      :: title     !< Page title.

   title = 'foresight'
   if (allocated(self%title)) then
      if (len(self%title) > 0) title = self%title
   endif
   call self%open_file(file)
   call self%put('<!DOCTYPE html>')
   call self%put('<html lang="en">')
   call self%put('<head>')
   call self%put('<meta charset="utf-8">')
   call self%put('<title>'//xml_escape(title)//'</title>')
   ! the caption's rule only with a caption: a page without one keeps its bytes
   if (allocated(self%caption)) then
      if (len(self%caption) > 0) then
         call self%put('<style>body{margin:0;background:'// &
                       trim(merge('#fff   ', self%theme%background, self%theme%is_classic()))// &
                       '}svg{display:block;user-select:none}.fs-caption{margin:6px 12px;font:14px/1.4 sans-serif;color:'// &
                       trim(self%theme%frame)//'}</style>')
      else
         call self%put('<style>body{margin:0;background:'// &
                       trim(merge('#fff   ', self%theme%background, self%theme%is_classic()))// &
                       '}svg{display:block;user-select:none}</style>')
      endif
   else
      call self%put('<style>body{margin:0;background:'// &
                    trim(merge('#fff   ', self%theme%background, self%theme%is_classic()))// &
                    '}svg{display:block;user-select:none}</style>')
   endif
   call self%put('</head>')
   call self%put('<body>')
   call self%open_svg(width, height, font_size, ' data-refresh="'//int_str(int(self%refresh, I8P))//'"')
   endsubroutine begin_page

   pure function wants_scene(self) result(wants)
   !< Whether the device writes the scene of a 3D view: yes, the viewer turns the view with the mouse.
   class(backend_html), intent(in) :: self  !< Device.
   logical                         :: wants !< Scenes written.

   wants = .true.
   endfunction wants_scene

   subroutine scene(self, json)
   !< The scene of a 3D view (foresight_scene3d's JSON) as the panel's `<metadata class="fs-scene">`.
   class(backend_html), intent(inout) :: self !< Device.
   character(len=*),    intent(in)    :: json !< Scene.

   ! no XML escaping needed: the scene's strings carry `&`, `<`, `>` as JSON \u escapes (a linear write of a large scene)
   call self%put('<metadata class="fs-scene">'//json//'</metadata>')
   endsubroutine scene

   subroutine end_page(self)
   !< Close the SVG, append the viewer script, close the page and publish it atomically.
   class(backend_html), intent(inout) :: self !< Device.

   ! the glyphs of the texts drawn from them (TeX math), defined once
   call self%glyph_defs
   call self%put('</svg>')
   ! the caption under the plot (`set terminal html caption`), BARUCH's rendering of its Markdown, sanitised
   if (allocated(self%caption)) then
      if (len(self%caption) > 0) call self%put('<div class="fs-caption">'//self%caption//'</div>')
   endif
   call self%put('<script>')
   if (self%iostat == 0_I4P) call write_viewer_js(self%output_unit(), self%iostat, self%iomsg)
   call self%put('</script>')
   call self%put('</body>')
   call self%put('</html>')
   call self%close_file
   endsubroutine end_page
endmodule foresight_backend_html
