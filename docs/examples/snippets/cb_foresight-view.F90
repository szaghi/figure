do frame = 1_int32, 60_int32
   if (.not. app%next_frame()) exit
   call ig_set_next_window(0.0_real64, 0.0_real64, 720.0_real64, 480.0_real64, always=.true.)
   if (ig_begin('Residuals')) call view%draw('history', fig, width=0.0_real64, height=0.0_real64)
   call ig_end()
enddo
write(output_unit, '(A,I0,A)') '60 frames: laid out ', view%renders, ' time(s)'
