changed = ig_button('200 more iterations')
if (changed) then
   n = n + 200_int32
   call build(fig, n)
endif
! the figure in the space left, laid out again when that space or the figure changes
call ig_foresight('history', fig, width=0.0_real64, height=0.0_real64, changed=changed)
