!< figure_style_editor, the style editor on the current path: the native layer's, Dear ImGui's and ImPlot's own.
module figure_style_editor
!< figure_style_editor, the style editor on the current path: the native layer's, Dear ImGui's and ImPlot's own.
!<
!< szaghi/figure#15 G3 (the hub map's H7, its last item, and H0 b). The seam's current-path implementation: the window
!< "Style editor" of native/figure_native.cpp's `fig_show_style_editor`, Dear ImGui's `ShowStyleEditor` under the header
!< "Dear ImGui" and the plots' style store's editor under "ImPlot" (ImPlot's `ShowStyleEditor`). The Fortran path's
!< (src/paths/fortran/hub/) is FIGURE's own, smaller editor, in Fortran, with the same argument, statuses and messages.
use, intrinsic :: iso_c_binding, only : c_int, c_loc, c_null_ptr
use figure_c_native, only : fig_show_style_editor

implicit none
private
public :: style_editor_show

contains
   recursive function style_editor_show(open) result(status)
   !< `fig_show_style_editor`: the window "Style editor"; with `open`, its close button sets it false.
   logical,        intent(inout), optional :: open   !< Window open (absent: no close button).
   integer(c_int)                          :: status !< Status: `FIG_ERR_STATE` outside a frame.
   integer(c_int), target                  :: o      !< C copy of `open`.

   if (present(open)) then
      o = merge(1_c_int, 0_c_int, open)
      status = fig_show_style_editor(c_loc(o))
      open = o == 1_c_int
   else
      status = fig_show_style_editor(c_null_ptr)
   endif
   endfunction style_editor_show
endmodule figure_style_editor
