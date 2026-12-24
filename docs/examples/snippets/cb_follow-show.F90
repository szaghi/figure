call ig_text('iteration '//itoa(it)//', script runs '//itoa(view%runs))
call view%show('history', width=0.0_real64, height=0.0_real64)
