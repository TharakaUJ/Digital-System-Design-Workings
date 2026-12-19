"""Exact IEEE 754-2008 binary32 reference for add/sub/mul/div.

Every result is computed exactly (Fraction) and rounded once, so it shares no
algorithm with the RTL. Rounding modes, flags and NaN rules match the RTL:
  rm   : 0 RNE, 1 RTZ, 2 RDN, 3 RUP
  flags: NV=16 DZ=8 OF=4 UF=2 NX=1 (tininess detected after rounding)
  NaN  : a NaN input is quieted and propagated (first operand first),
         otherwise an invalid operation returns 0x7FC00000.
"""
from fractions import Fraction

NV, DZ, OF, UF, NX = 16, 8, 4, 2, 1
RNE, RTZ, RDN, RUP = range(4)
ADD, SUB, MUL, DIV = range(4)
QNAN, INF, MAXF = 0x7FC00000, 0x7F800000, 0x7F7FFFFF
HALF = Fraction(1, 2)


def fields(x):
    return x >> 31, (x >> 23) & 0xFF, x & 0x7FFFFF


def is_nan(x):
    return (x & 0x7FFFFFFF) > INF


def is_snan(x):
    return is_nan(x) and not (x >> 22) & 1


def is_inf(x):
    return (x & 0x7FFFFFFF) == INF


def is_zero(x):
    return (x & 0x7FFFFFFF) == 0


def value(x):
    """Exact value of a finite binary32 pattern (sign of zero is lost)."""
    s, e, f = fields(x)
    m, e = (f, 1) if e == 0 else (f | 1 << 23, e)
    v = Fraction(m) * Fraction(2) ** (e - 150)
    return -v if s else v


def floor_log2(v):
    e = v.numerator.bit_length() - v.denominator.bit_length()
    return e - 1 if v < Fraction(2) ** e else e


def round_up(rm, sign, lsb, rem):
    """Round-up decision for a discarded fraction rem in [0, 1)."""
    if rem == 0 or rm == RTZ:
        return 0
    if rm == RNE:
        return int(rem > HALF or (rem == HALF and lsb))
    return sign if rm == RDN else 1 - sign


def round_mag(sign, v, rm):
    """Round an exact magnitude v > 0. Returns (bits, flags)."""
    e = floor_log2(v)
    q = max(e, -126) - 23                      # weight of one ulp
    scaled = v / Fraction(2) ** q
    n = scaled.numerator // scaled.denominator
    rem = scaled - n
    n += round_up(rm, sign, n & 1, rem)
    flags = NX if rem else 0

    if flags and e < -126:                     # tiny after rounding?
        s2 = v / Fraction(2) ** (e - 23)
        n2 = s2.numerator // s2.denominator
        n2 += round_up(rm, sign, n2 & 1, s2 - n2)
        if n2 * Fraction(2) ** (e - 23) < Fraction(2) ** -126:
            flags |= UF

    if n == 1 << 24:
        n, q = n >> 1, q + 1
    exp, frac = (q + 150, n - (1 << 23)) if n >= 1 << 23 else (0, n)

    if exp >= 255:
        to_inf = rm == RNE or (rm == RDN and sign) or (rm == RUP and not sign)
        return sign << 31 | (INF if to_inf else MAXF), flags | OF | NX
    return sign << 31 | exp << 23 | frac, flags


def reference(op, rm, a, b):
    """Returns (result bits, flags)."""
    sa = a >> 31
    sb = (b >> 31) ^ (op == SUB)               # effective sign of b (add/sub)
    sx = (a >> 31) ^ (b >> 31)                 # sign for mul/div

    if is_nan(a) or is_nan(b):
        return (a if is_nan(a) else b) | 1 << 22, NV if is_snan(a) or is_snan(b) else 0

    if op in (ADD, SUB):
        if is_inf(a) and is_inf(b) and sa != sb:
            return QNAN, NV
        if is_inf(a) or is_inf(b):
            return (sa if is_inf(a) else sb) << 31 | INF, 0
        s = value(a) + (value(b) if op == ADD else -value(b))
        if s == 0:
            return (sa if sa == sb else int(rm == RDN)) << 31, 0
    elif op == MUL:
        if (is_inf(a) and is_zero(b)) or (is_zero(a) and is_inf(b)):
            return QNAN, NV
        if is_inf(a) or is_inf(b):
            return sx << 31 | INF, 0
        s = value(a) * value(b)
        if s == 0:
            return sx << 31, 0
    else:
        if (is_inf(a) and is_inf(b)) or (is_zero(a) and is_zero(b)):
            return QNAN, NV
        if is_inf(a):
            return sx << 31 | INF, 0
        if is_zero(b):
            return sx << 31 | INF, DZ
        if is_inf(b) or is_zero(a):
            return sx << 31, 0
        s = value(a) / value(b)

    return round_mag(int(s < 0), abs(s), rm)
