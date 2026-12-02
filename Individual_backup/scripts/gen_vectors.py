"""Test-vector generator for the FPU testbench.

Each line: op rm a b expected flags   (op/rm decimal, the rest hex)

Vectors = every pair of special/boundary values x every op x every rounding
mode, plus random vectors from several scenarios aimed at the hard corners
(alignment, cancellation, subnormals, overflow, exact results and ties).

    python3 gen_vectors.py --count 100000 --seed 1 --out build/vectors.txt
"""
import argparse
import random

from fpref import ADD, SUB, MUL, DIV, reference

SPECIALS = [
    0x00000000, 0x80000000,                                     # +-0
    0x00000001, 0x80000001, 0x007FFFFF, 0x807FFFFF,             # subnormals
    0x00400000, 0x00800000, 0x80800000, 0x00800001,             # min normal
    0x3F800000, 0xBF800000, 0x3F800001, 0x3F7FFFFF,             # +-1, 1+-ulp
    0x3F000000, 0x40000000, 0x40400000, 0x4B000000, 0x4B800000, # 0.5 2 3 2^23 2^24
    0x34000000, 0x7F000000, 0x7F7FFFFF, 0xFF7FFFFF,             # 2^-23 2^127 +-max
    0x7F800000, 0xFF800000,                                     # +-inf
    0x7FC00000, 0xFFC00000, 0x7FFFFFFF, 0x7F800001, 0xFFBFFFFF, # NaNs (q, q, q, s, s)
]


def frac(r):
    """Mantissa biased toward rounding-sensitive patterns."""
    k = r.randrange(10)
    if k == 0:
        return 0
    if k == 1:
        return 0x7FFFFF
    if k == 2:
        return 1 << r.randrange(23)
    if k == 3:
        return (r.getrandbits(23) >> r.randrange(23)) << r.randrange(23) & 0x7FFFFF
    if k == 4:
        return r.getrandbits(23) | ((1 << r.randrange(24)) - 1)
    return r.getrandbits(23)


def pack(s, e, f):
    return s << 31 | min(max(e, 0), 254) << 23 | f


def operands(op, r):
    sc = r.choices(range(8), weights=[2, 3, 4, 3, 3, 3, 3, 3])[0]
    sa, sb = r.getrandbits(1), r.getrandbits(1)
    ea, eb = r.randint(1, 254), r.randint(1, 254)
    fa, fb = frac(r), frac(r)

    if sc == 0:                                   # any bit pattern
        return r.getrandbits(32), r.getrandbits(32)
    if sc == 2:                                   # close exponents (alignment)
        eb = ea + r.choice([0, 0, 1, -1, 2, -2, 3, 24, 25, 26, 27, -26, -27, -28])
    elif sc == 3:                                 # cancellation
        eb, fb = ea, fa ^ (r.choice([0, 1 << r.randrange(23)]))
        if r.getrandbits(1) and ea > 1:
            eb, fb = ea - 1, 0x7FFFFF if fa < 0x400000 else fb
        sb = (1 - sa) if op == ADD else sa
    elif sc == 4:                                 # subnormal inputs
        ea = r.choice([0, 0, 1, 2])
        eb = r.choice([0, 0, 1, 2, ea, r.randint(1, 254)])
    elif sc == 5:                                 # result near underflow
        tgt = r.randint(-30, 3)
        if op == MUL:
            eb = tgt + 127 - ea
        elif op == DIV:
            eb = ea + 127 - tgt
        else:
            ea, eb = r.randint(0, 3), r.randint(0, 3)
    elif sc == 6:                                 # result near overflow
        tgt = r.randint(252, 256)
        if op == MUL:
            eb = tgt + 127 - ea
        elif op == DIV:
            eb = ea + 127 - tgt
        else:
            ea, eb = r.randint(252, 254), r.randint(252, 254)
    elif sc == 7:                                 # few-bit mantissas: exact, ties
        fa = (r.getrandbits(23) >> r.randrange(23)) << r.randrange(23) & 0x7FFFFF
        fb = (r.getrandbits(23) >> r.randrange(23)) << r.randrange(23) & 0x7FFFFF
    return pack(sa, ea, fa), pack(sb, eb, fb)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--count", type=int, default=100000)
    ap.add_argument("--seed", type=int, default=1)
    ap.add_argument("--out", default="build/vectors.txt")
    args = ap.parse_args()
    r = random.Random(args.seed)

    cases = [(op, rm, a, b) for op in range(4) for rm in range(4)
             for a in SPECIALS for b in SPECIALS]
    for _ in range(args.count):
        op = r.randrange(4)
        a, b = operands(op, r)
        if op == DIV and r.randrange(8) == 0:     # exact quotient: (x*y)/y
            x, y = pack(r.getrandbits(1), r.randint(100, 150), frac(r) & 0x7FF000), \
                   pack(r.getrandbits(1), r.randint(100, 150), frac(r) & 0x7FF000)
            a, b = reference(MUL, 0, x, y)[0], y
        cases.append((op, r.randrange(4), a, b))

    with open(args.out, "w") as f:
        for op, rm, a, b in cases:
            res, fl = reference(op, rm, a, b)
            f.write(f"{op} {rm} {a:08x} {b:08x} {res:08x} {fl:02x}\n")
    print(f"{len(cases)} vectors -> {args.out}")


if __name__ == "__main__":
    main()
