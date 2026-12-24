type(figure_object), intent(inout) :: fig   !< The figure.
integer(int32),      intent(in)    :: n     !< Iterations.
real(real64)                       :: it(n) !< Iteration.
integer(int32)                     :: i     !< Counter.

it = [(real(i, real64), i = 1_int32, n)]
call fig%init()
call fig%set_title('Residuals')
call fig%set_xlabel('iteration')
call fig%set_ylabel('residual')
call fig%set_logscale('y')
call fig%set_grid()
call fig%set_key(position='top right', box=.true.)
call fig%plot(it, exp(-it / 90.0_real64) * (1.0_real64 + 0.3_real64 * sin(it / 7.0_real64)), title='continuity', &
              with='lines', lw=2.0_real64)
call fig%plot(it, 0.3_real64 * exp(-it / 120.0_real64), title='momentum', with='lines', lw=2.0_real64, dt=2)
