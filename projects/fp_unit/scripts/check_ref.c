/* Cross-checks a vector file against the host CPU's IEEE 754 hardware, so the
 * Python reference is validated independently of the RTL.
 * Any NaN matches any NaN (payload choice is implementation-defined here).
 *
 *   gcc -O0 -frounding-math -o check_ref check_ref.c -lm && ./check_ref vectors.txt
 */
#include <fenv.h>
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

static float as_f(uint32_t x) { float f; memcpy(&f, &x, 4); return f; }
static uint32_t as_u(float f) { uint32_t x; memcpy(&x, &f, 4); return x; }

int main(int argc, char **argv)
{
    static const int modes[4] = {FE_TONEAREST, FE_TOWARDZERO, FE_DOWNWARD, FE_UPWARD};
    FILE *fp = argc > 1 ? fopen(argv[1], "r") : NULL;
    if (!fp) { fprintf(stderr, "usage: check_ref vectors.txt\n"); return 2; }

    unsigned op, rm, a, b, exp_res, exp_fl;
    long n = 0, bad = 0;
    while (fscanf(fp, "%u %u %x %x %x %x", &op, &rm, &a, &b, &exp_res, &exp_fl) == 6) {
        volatile float x = as_f(a), y = as_f(b), z;
        fesetround(modes[rm]);
        feclearexcept(FE_ALL_EXCEPT);
        switch (op) {
        case 0: z = x + y; break;
        case 1: z = x - y; break;
        case 2: z = x * y; break;
        default: z = x / y; break;
        }
        int ex = fetestexcept(FE_ALL_EXCEPT);
        unsigned fl = (ex & FE_INVALID ? 16 : 0) | (ex & FE_DIVBYZERO ? 8 : 0) |
                      (ex & FE_OVERFLOW ? 4 : 0) | (ex & FE_UNDERFLOW ? 2 : 0) |
                      (ex & FE_INEXACT ? 1 : 0);
        uint32_t got = as_u(z);
        int same = got == exp_res || (isnan(z) && isnan(as_f(exp_res)));
        n++;
        if (!same || fl != exp_fl) {
            if (bad++ < 20)
                printf("MISMATCH op=%u rm=%u a=%08x b=%08x  hw=%08x/%02x ref=%08x/%02x\n",
                       op, rm, a, b, got, fl, exp_res, exp_fl);
        }
    }
    printf("check_ref: %ld vectors, %ld mismatches\n", n, bad);
    return bad != 0;
}
