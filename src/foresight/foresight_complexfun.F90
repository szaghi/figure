!< foresight_complexfun: gnuplot 6.0's complex special functions (complexfun.c, +COMPLEX_FUNCS): Sign(z), LambertW(z,k),
!< lnGamma(z), igamma(a,z) and zeta(s) of complex arguments.
module foresight_complexfun
!< foresight_complexfun: gnuplot 6.0's complex special functions (complexfun.c, +COMPLEX_FUNCS): Sign(z), LambertW(z,k),
!< lnGamma(z), igamma(a,z) and zeta(s) of complex arguments.
!<
!< Translated to Fortran from gnuplot 6.0.0's complexfun.c, under its BSD 2-clause license:
!<
!< Copyright Ethan A Merritt 2019-2021
!<
!< Redistribution and use in source and binary forms, with or without modification, are permitted provided that the
!< following conditions are met: Redistributions of source code must retain the above copyright notice, this list of
!< conditions and the following disclaimer. Redistributions in binary form must reproduce the above copyright notice,
!< this list of conditions and the following disclaimer in the documentation and/or other materials provided with the
!< distribution.
!<
!< THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES,
!< INCLUDING, BUT NOT LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
!< DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL,
!< SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR
!< SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY,
!< WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
!< OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
!<
!< The algorithms are complexfun.c's: LambertW by Halley's iteration from Corless et al's starting points (with
!< gnuplot's windows), lnGamma by the 14-term Lanczos approximation and the reflection formula, igamma by Shea's AS239
!< (series or continued fraction), Gauss-Legendre quadrature for large a and Abramowitz & Stegun 6.5.29 for real(z) < 0,
!< zeta by Borwein's algorithm 3 and the reflection formula. The complex elementary functions are Fortran's intrinsics
!< (glibc's cexp, clog, cpow, csin under gfortran): results agree with gnuplot's to a few ulps, not bit for bit.
use, intrinsic :: ieee_arithmetic, only : ieee_is_nan, ieee_positive_inf, ieee_quiet_nan, ieee_value
use penf, only : I4P, R8P

implicit none
private
public :: cf_sign
public :: cf_lambertw
public :: cf_lngamma
public :: cf_igamma
public :: cf_zeta

real(R8P),    parameter :: PI = 3.14159265358979323846_R8P            !< M_PI.
real(R8P),    parameter :: E_ONE = 2.71828182845904523536_R8P         !< e, lambert_initial's.
real(R8P),    parameter :: VERYLARGE = huge(1.0_R8P) / 2.0_R8P        !< gnuplot's VERYLARGE, DBL_MAX/2-1.
real(R8P),    parameter :: DBL_EPS = epsilon(1.0_R8P)                 !< DBL_EPSILON.
real(R8P),    parameter :: FLT_MAX = 3.40282346638528859811704183484516925440e+38_R8P !< IGAMMA_OVERFLOW.
real(R8P),    parameter :: IGAMMA_PRECISION = 1.0e-14_R8P             !< complexfun.c's.
real(R8P),    parameter :: LAMBERT_CONVERGENCE = 1.0e-13_R8P          !< complexfun.c's.
integer(I4P), parameter :: LAMBERT_MAXITER = 300_I4P                  !< complexfun.c's.
real(R8P),    parameter :: LANCZOS(0:14) = [0.99999999999999709182_R8P, &
   57.156235665862923517_R8P, -59.597960355475491248_R8P, 14.136097974741747174_R8P, -0.49191381609762019978_R8P, &
   0.33994649984811888699e-4_R8P, 0.46523628927048575665e-4_R8P, -0.98374475304879564677e-4_R8P, &
   0.15808870322491248884e-3_R8P, -0.21026444172410488319e-3_R8P, 0.21743961811521264320e-3_R8P, &
   -0.16431810653676389022e-3_R8P, 0.84418223983852743293e-4_R8P, -0.26190838401581408670e-4_R8P, &
   0.36899182659531622704e-5_R8P] !< The Lanczos coefficients.
real(R8P),    parameter :: GL_Y(18) = [0.0021695375159141994_R8P, &
   0.011413521097787704_R8P, 0.027972308950302116_R8P, 0.051727015600492421_R8P, 0.082502225484340941_R8P, &
   0.12007019910960293_R8P, 0.16415283300752470_R8P, 0.21442376986779355_R8P, 0.27051082840644336_R8P, &
   0.33199876341447887_R8P, 0.39843234186401943_R8P, 0.46931971407375483_R8P, 0.54413605556657973_R8P, &
   0.62232745288031077_R8P, 0.70331500465597174_R8P, 0.78649910768313447_R8P, 0.87126389619061517_R8P, &
   0.95698180152629142_R8P] !< Gauss-Legendre abscissae (Numerical Recipes 6.2).
real(R8P),    parameter :: GL_W(18) = [0.0055657196642445571_R8P, &
   0.012915947284065419_R8P, 0.020181515297735382_R8P, 0.027298621498568734_R8P, 0.034213810770299537_R8P, &
   0.040875750923643261_R8P, 0.047235083490265582_R8P, 0.053244713977759692_R8P, 0.058860144245324798_R8P, &
   0.064039797355015485_R8P, 0.068745323835736408_R8P, 0.072941885005653087_R8P, 0.076598410645870640_R8P, &
   0.079687828912071670_R8P, 0.082187266704339706_R8P, 0.084078218979661945_R8P, 0.085346685739338721_R8P, &
   0.085983275670394821_R8P] !< Gauss-Legendre weights.

contains
   elemental function cf_sign(z) result(w)
   !< Sign(z) = z/|z|, 0 at 0: complexfun.c f_Sign.
   complex(R8P), intent(in) :: z !< Argument.
   complex(R8P)             :: w !< Value.

   w = z
   if (z /= (0.0_R8P, 0.0_R8P)) w = z / abs(z)
   endfunction cf_sign

   pure function cf_lambertw(z, k) result(w)
   !< LambertW(z, k), the k-th branch of W(z) exp(W(z)) = z: complexfun.c LambertW (Halley's iteration to 1e-13, at most
   !< 300 steps, from lambert_initial). NaN for z = 0 off the principal branch.
   complex(R8P), intent(in) :: z !< Argument.
   integer(I4P), intent(in) :: k !< Branch.
   complex(R8P)             :: w !< Value.
   complex(R8P)             :: wprev, delta, d1, d2
   real(R8P)                :: residual
   integer(I4P)             :: i

   if (z == (0.0_R8P, 0.0_R8P)) then
      if (k == 0_I4P) then
         w = (0.0_R8P, 0.0_R8P)
      else
         w = cmplx(ieee_value(1.0_R8P, ieee_quiet_nan), 0.0_R8P, R8P)
      endif
      return
   endif
   if ((k == 0_I4P .or. k == -1_I4P) .and. abs(real(z, R8P) + exp(-1.0_R8P)) < LAMBERT_CONVERGENCE .and. &
       aimag(z) == 0.0_R8P) then
      w = (-1.0_R8P, 0.0_R8P)
      return
   endif
   if (k == 0_I4P .and. abs(real(z, R8P) - exp(1.0_R8P)) < LAMBERT_CONVERGENCE .and. aimag(z) == 0.0_R8P) then
      w = (1.0_R8P, 0.0_R8P)
      return
   endif
   w = lambert_initial(z, k)
   do i = 1_I4P, LAMBERT_MAXITER
      wprev = w
      delta = w * exp(w) - z
      d1 = exp(w) + w * exp(w)
      d2 = 2.0_R8P * exp(w) + w * exp(w)
      w = w - 2.0_R8P * (delta * d1) / (2.0_R8P * d1 * d1 - delta * d2)
      residual = abs(w - wprev)
      if (residual < LAMBERT_CONVERGENCE) exit
   enddo
   endfunction cf_lambertw

   pure function lambert_initial(z, k) result(ip)
   !< complexfun.c lambert_initial: Halley's starting point, Corless et al (4.20), (4.22) near the branch point, Pade
   !< approximants near 0.5 (gnuplot's windows 1.2, 0.9, 0.5).
   complex(R8P), intent(in) :: z  !< Argument.
   integer(I4P), intent(in) :: k  !< Branch.
   complex(R8P)             :: ip !< Starting point.
   complex(R8P)             :: branch, p
   real(R8P)                :: dist

   branch = cmplx(0.0_R8P, 2.0_R8P * PI * real(k, R8P), R8P)
   ip = log(z) + branch
   if (ip == (0.0_R8P, 0.0_R8P)) then
      ! glibc's clog(0) is -Inf: the term +Inf (a later window replaces it), without the division by zero flag
      ip = cmplx(ieee_value(1.0_R8P, ieee_positive_inf), 0.0_R8P, R8P)
   else
      ip = ip - log(ip)
   endif
   dist = abs(z - (-1.0_R8P / E_ONE))
   if (dist <= 1.2_R8P) then
      p = sqrt(2.0_R8P * (E_ONE * z + 1.0_R8P))
      if (k == 0_I4P) then
         if (real(z, R8P) > 0.0_R8P .or. dist < 0.9_R8P) &
            ip = -1.0_R8P + p - (1.0_R8P / 3.0_R8P) * p * p + (11.0_R8P / 72.0_R8P) * p * p * p
      endif
      if (k == -1_I4P .and. aimag(z) > 0.0_R8P) then
         if (dist < 0.9_R8P) ip = -1.0_R8P - p - (1.0_R8P / 3.0_R8P) * p * p - (11.0_R8P / 72.0_R8P) * p * p * p
      endif
   endif
   if (k == 0_I4P .and. abs(z - 0.5_R8P) <= 0.5_R8P) &
      ip = (0.35173371_R8P * (0.1237166_R8P + 7.061302897_R8P * z)) / (2.0_R8P + 0.827184_R8P * (1.0_R8P + 2.0_R8P * z))
   if (k == -1_I4P .and. abs(z - 0.5_R8P) <= 0.5_R8P) &
      ip = -(((2.2591588985_R8P, 4.22096_R8P) * ((-14.073271_R8P, -33.767687754_R8P) * z &
           - (12.7127_R8P, -19.071643_R8P) * (1.0_R8P + 2.0_R8P * z))) &
           / (2.0_R8P - (17.23103_R8P, -10.629721_R8P) * (1.0_R8P + 2.0_R8P * z)))
   endfunction lambert_initial

   pure function cf_lngamma(z) result(w)
   !< lnGamma(z) over the complex plane: complexfun.c f_lnGamma, VERYLARGE at the poles (the negative integers), the
   !< reflection formula for real(z) < 0.5 with the imaginary part shifted by 2 pi to keep the surface continuous but
   !< across the negative real axis.
   complex(R8P), intent(in) :: z !< Argument.
   complex(R8P)             :: w !< Value.
   complex(R8P)             :: t1
   real(R8P), parameter     :: LNPI = 1.14472988584940017414342735_R8P !< ln(pi).
   real(R8P)                :: zr, zi, treal, timag

   zr = real(z, R8P)
   zi = aimag(z)
   if (zr < 0.0_R8P .and. abs(zi) <= DBL_EPS .and. abs(zr - anint(zr)) <= DBL_EPS) then
      w = cmplx(VERYLARGE, 0.0_R8P, R8P)
      return
   endif
   if (zr < 0.5_R8P) then
      w = lngamma_lanczos(cmplx(1.0_R8P - zr, -zi, R8P))
      t1 = log(sin(cmplx(PI * zr, PI * zi, R8P)))
      treal = LNPI - real(w, R8P) - real(t1, R8P)
      timag = -aimag(w) - aimag(t1)
      timag = timag + sgn(zi) * 2.0_R8P * PI * floor((zr + 0.5_R8P) / 2.0_R8P)
      w = cmplx(treal, timag, R8P)
   else
      w = lngamma_lanczos(z)
   endif
   endfunction cf_lngamma

   pure function lngamma_lanczos(z) result(f)
   !< complexfun.c lnGamma: the 14-term Lanczos approximation (Numerical Recipes form), for real(z) > 0.
   complex(R8P), intent(in) :: z !< Argument.
   complex(R8P)             :: f !< ln Gamma(z).
   real(R8P), parameter     :: SQRT2PI = 2.5066282746310005_R8P !< sqrt(2 pi).
   real(R8P), parameter     :: G = 671.0_R8P / 128.0_R8P         !< Lanczos g.
   complex(R8P)             :: s, temp
   integer(I4P)             :: k

   s = cmplx(LANCZOS(0), 0.0_R8P, R8P)
   do k = 1_I4P, 14_I4P
      s = s + LANCZOS(k) / (z + real(k, R8P))
   enddo
   if (z == (1.0_R8P, 0.0_R8P) .or. z == (2.0_R8P, 0.0_R8P)) then
      f = (0.0_R8P, 0.0_R8P)
      return
   endif
   temp = z + G
   temp = (z + 0.5_R8P) * log(temp) - temp
   f = temp + log(SQRT2PI * s / z)
   endfunction lngamma_lanczos

   pure subroutine cf_igamma(a, z, w, ok)
   !< igamma(a, z), the lower incomplete gamma function P(a, z) for complex a (real(a) > 0) and z: complexfun.c f_Igamma
   !< and Igamma. `ok` false where gnuplot's is NaN (real(a) <= 0, no convergence, overflow).
   complex(R8P), intent(in)  :: a  !< Parameter.
   complex(R8P), intent(in)  :: z  !< Argument.
   complex(R8P), intent(out) :: w  !< Value.
   logical,      intent(out) :: ok !< Defined.
   complex(R8P)              :: arg, aa, an, b, pn1, pn2, pn3, pn4, pn5, pn6, rn, rnold
   integer(I4P)              :: i

   ok = .true.
   w = (0.0_R8P, 0.0_R8P)
   if (real(a, R8P) <= 0.0_R8P) then
      ok = .false.
      return
   endif
   if (z == (0.0_R8P, 0.0_R8P)) return
   if (real(z, R8P) < 0.0_R8P .and. aimag(a) == 0.0_R8P) then
      if (real(a, R8P) < 75.0_R8P) then
         call igamma_negative_z(real(a, R8P), z, w, ok)
         return
      endif
   endif
   if (abs(a) > 100.0_R8P .and. abs(z - a) / abs(a) < 0.2_R8P) then
      w = igamma_gl(a, z)
      return
   endif
   arg = exp(a * log(z) - z - lngamma_lanczos(a + 1.0_R8P))
   if ((abs(z) > 1.0_R8P) .and. (abs(z) >= abs(a) + 2.0_R8P)) then
      ! the continued fraction
      aa = 1.0_R8P - a
      b = aa + z + 1.0_R8P
      pn1 = (1.0_R8P, 0.0_R8P)
      pn2 = z
      pn3 = z + 1.0_R8P
      pn4 = z * b
      rnold = pn3 / pn4
      do i = 1_I4P, 2000_I4P
         aa = aa + 1.0_R8P
         b = b + 2.0_R8P
         an = aa * real(i, R8P)
         pn5 = b * pn3 - an * pn1
         pn6 = b * pn4 - an * pn2
         if (ieee_is_nan(abs(pn5)) .or. ieee_is_nan(abs(pn6))) then
            ok = .false.
            return
         endif
         if (pn6 /= (0.0_R8P, 0.0_R8P)) then
            rn = pn5 / pn6
            if (abs(rnold - rn) <= min(IGAMMA_PRECISION, IGAMMA_PRECISION * abs(rn))) then
               w = 1.0_R8P - arg * rn * a
               return
            endif
            rnold = rn
         endif
         pn1 = pn3
         pn2 = pn4
         pn3 = pn5
         pn4 = pn6
         if (abs(pn5) >= FLT_MAX) then
            pn1 = pn1 / FLT_MAX
            pn2 = pn2 / FLT_MAX
            pn3 = pn3 / FLT_MAX
            pn4 = pn4 / FLT_MAX
         endif
      enddo
   else
      ! Pearson's series
      aa = a
      an = (1.0_R8P, 0.0_R8P)
      b = (1.0_R8P, 0.0_R8P)
      do i = 0_I4P, 1000_I4P
         aa = aa + 1.0_R8P
         an = an * (z / aa)
         b = b + an
         w = arg * b
         if (abs(an) < abs(b) * IGAMMA_PRECISION) return
      enddo
   endif
   ok = .false.
   endsubroutine cf_igamma

   pure function igamma_gl(a, z) result(w)
   !< complexfun.c Igamma_GL: P(a, z) by 18-point Gauss-Legendre quadrature, for large |a| (Numerical Recipes 6.2).
   complex(R8P), intent(in) :: a !< Parameter.
   complex(R8P), intent(in) :: z !< Argument.
   complex(R8P)             :: w !< Value.
   complex(R8P)             :: a1, lna1, sqrta1, s, t, xu
   integer(I4P)             :: j

   a1 = a - 1.0_R8P
   lna1 = log(a1)
   sqrta1 = sqrt(a1)
   s = (0.0_R8P, 0.0_R8P)
   if (abs(z) > abs(a1)) then
      xu = cmplx(max(abs(a1 + 11.5_R8P * sqrta1), abs(z + 6.0_R8P * sqrta1)), 0.0_R8P, R8P)
   else
      xu = cmplx(min(abs(a1 - 7.5_R8P * sqrta1), abs(z - 5.0_R8P * sqrta1)), 0.0_R8P, R8P)
   endif
   do j = 1_I4P, 18_I4P
      t = z + (xu - z) * GL_Y(j)
      s = s + GL_W(j) * exp(-(t - a1) + a1 * (log(t) - lna1))
   enddo
   w = s * (xu - z) * exp(a1 * (lna1 - 1.0_R8P) - lngamma_lanczos(a))
   if (abs(z) > abs(a1)) then
      w = 1.0_R8P - w
   else
      w = -w
   endif
   endfunction igamma_gl

   pure subroutine igamma_negative_z(a, z, w, ok)
   !< complexfun.c Igamma_negative_z: P(a, z) for real(z) < 0 and real a < 75 by the series of gamma*(a, z),
   !< Abramowitz & Stegun 6.5.29. `ok` false on overflow.
   real(R8P),    intent(in)  :: a  !< Parameter.
   complex(R8P), intent(in)  :: z  !< Argument.
   complex(R8P), intent(out) :: w  !< Value.
   logical,      intent(out) :: ok !< Defined.
   complex(R8P)              :: t, v
   real(R8P)                 :: p
   integer(I4P)              :: k

   ok = .true.
   t = cmplx(1.0_R8P / a, 0.0_R8P, R8P)
   v = t
   do k = 0_I4P, 999_I4P
      p = (a + real(k, R8P)) / (a + real(k, R8P) + 1.0_R8P)
      t = t * (-z * p / real(k + 1_I4P, R8P))
      v = v + t
      if (.not. (abs(t) < VERYLARGE)) then
         ok = .false.
         w = (0.0_R8P, 0.0_R8P)
         return
      endif
      if (abs(t / v) < IGAMMA_PRECISION) exit
   enddo
   w = v * z**cmplx(a, 0.0_R8P, R8P) / exp(lngamma_lanczos(cmplx(a, 0.0_R8P, R8P)))
   endsubroutine igamma_negative_z

   pure function cf_zeta(s) result(w)
   !< zeta(s), Riemann zeta of a complex s: complexfun.c f_zeta (1 for real(s) > 55, NaN below -170, 0 at the negative
   !< even integers, the reflection formula for real(s) < 0, Borwein's algorithm 3 else).
   complex(R8P), intent(in) :: s !< Argument.
   complex(R8P)             :: w !< Value.
   integer(I4P)             :: is

   if (real(s, R8P) > 55.0_R8P) then
      w = (1.0_R8P, 0.0_R8P)
   elseif (real(s, R8P) < -170.0_R8P) then
      w = cmplx(ieee_value(1.0_R8P, ieee_quiet_nan), 0.0_R8P, R8P)
   elseif (real(s, R8P) < 0.0_R8P) then
      if (aimag(s) == 0.0_R8P .and. real(s, R8P) == aint(real(s, R8P))) then
         is = -int(aint(real(s, R8P)), I4P)
         if (iand(is, 1_I4P) == 0_I4P) then
            w = (0.0_R8P, 0.0_R8P)
            return
         endif
      endif
      w = (2.0_R8P, 0.0_R8P)**s * (PI, 0.0_R8P)**(s - 1.0_R8P) * sin(PI * s / 2.0_R8P) * &
          exp(lngamma_lanczos(1.0_R8P - s)) * riemann_zeta(1.0_R8P - s)
   else
      w = riemann_zeta(s)
   endif
   endfunction cf_zeta

   pure function riemann_zeta(s) result(v)
   !< complexfun.c Riemann_zeta: Borwein's algorithm 3 with n = 18 terms, for real(s) >= 0.
   complex(R8P), intent(in) :: s !< Argument.
   complex(R8P)             :: v !< Value.
   integer(I4P), parameter  :: N = 18_I4P           !< Terms.
   real(R8P),    parameter  :: TWO_N = 262144.0_R8P !< 2**N.
   complex(R8P)             :: sm
   real(R8P)                :: ej_sum, ej_term, ej_sign
   integer(I4P)             :: j

   sm = (0.0_R8P, 0.0_R8P)
   ej_sign = 1.0_R8P
   do j = 0_I4P, N - 1_I4P
      sm = sm + ej_sign * (-TWO_N) / cmplx(real(j + 1_I4P, R8P), 0.0_R8P, R8P)**s
      ej_sign = -ej_sign
   enddo
   ej_sum = 1.0_R8P
   ej_term = 1.0_R8P
   do j = N, 2_I4P * N - 1_I4P
      sm = sm + ej_sign * (ej_sum - TWO_N) / cmplx(real(j + 1_I4P, R8P), 0.0_R8P, R8P)**s
      ej_sign = -ej_sign
      ej_term = ej_term * real(2_I4P * N - j, R8P)
      ej_term = ej_term / real(j - N + 1_I4P, R8P)
      ej_sum = ej_sum + ej_term
   enddo
   v = -sm / (TWO_N * (1.0_R8P - (2.0_R8P, 0.0_R8P)**(1.0_R8P - s)))
   endfunction riemann_zeta

   elemental function sgn(x) result(s)
   !< gnuplot's sgn: -1, 0 or 1.
   real(R8P), intent(in) :: x !< Value.
   real(R8P)             :: s !< Sign.

   s = 0.0_R8P
   if (x > 0.0_R8P) s = 1.0_R8P
   if (x < 0.0_R8P) s = -1.0_R8P
   endfunction sgn
endmodule foresight_complexfun
