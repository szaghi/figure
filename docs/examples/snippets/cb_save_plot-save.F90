if (next > 0_int32) then                                  ! a format to save, and none waiting
   call app%save_plot('Damped oscillation', trim(FILES(next)), stat=stat)
   next = -next                                           ! asked: wait for its outcome
endif
call app%plot_result(written, done, note, stat)           ! every frame: done once, after the write
if (done) then
   if (stat == FIG_OK) then
      message = 'saved '//written
   else
      message = figure_last_error()                       ! the file cannot be written
   endif
   next = -next + 1_int32                                 ! the next format
   if (next > size(FILES)) next = 0_int32
endif
