call sc%init('cb_turn.svg')
call sc%run_text('set title "pressure"; set view 55, 35; set isosamples 40; set pm3d at s; set contour base'// &
                 new_line('a')//'set xrange [-2:2]; set yrange [-2:2]; set xlabel "x"; set ylabel "y"'//         &
                 new_line('a')//'splot exp(-(x**2 + 2*y**2)/2) * cos(2*x) w pm3d t "p"', iostat, iomsg)
