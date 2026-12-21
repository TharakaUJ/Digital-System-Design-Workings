#!/usr/bin/env python3
"""Command line for the multiplier / divider / matrix multiplier on the DE2-115.

Talks to the board over the USB-Blaster JTAG cable (quartus_stp runs
scripts/jtag_bridge.tcl), or to the same RTL simulated in Icarus (--sim).
Every answer from the hardware is checked against Python's own arithmetic.

    python3 scripts/fpga_cli.py                 # board (make cli)
    python3 scripts/fpga_cli.py --sim arith     # simulation (make cli_sim UNIT=arith)
    python3 scripts/fpga_cli.py -c "mul 32 -5 7 s" -c "test 100"   # run commands and exit
"""
import argparse
import cmd
import os
import pty
import re
import random
import shlex
import subprocess
import sys

ARITH_ID, MATMUL_ID = 0xA417, 0x3A7B
L_ARITH, L_MATMUL = 304, 980
WSEL = {8: 0, 16: 1, 32: 2, 64: 3, 128: 4}
CLOCK_MHZ = {"arith": 25, "matmul": 50}
HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT = os.path.dirname(HERE)


# --------------------------------------------------------------------------- link
class Link:
    """W/R line protocol to jtag_bridge.tcl (board) or the +stdin testbench (sim)."""

    ANSI = re.compile(r"\x1b\[[0-9;]*[A-Za-z]")

    def __init__(self, argv, what, use_pty=False):
        """use_pty: quartus_stp holds back all of its output until it exits when
        stdout is a pipe, so on the board its stdout is a pseudo-terminal."""
        self.what = what
        self.noise = []
        try:
            if use_pty:
                master, slave = pty.openpty()
                self.p = subprocess.Popen(argv, cwd=PROJECT, stdin=subprocess.PIPE,
                                          stdout=slave, stderr=slave, text=True, bufsize=1)
                os.close(slave)
                self.out = os.fdopen(master, "r", buffering=1, errors="replace")
            else:
                self.p = subprocess.Popen(argv, cwd=PROJECT, stdin=subprocess.PIPE,
                                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                          text=True, bufsize=1)
                self.out = self.p.stdout
        except FileNotFoundError:
            sys.exit(f"Cannot start {argv[0]}")
        first = self._reply()
        if not first.startswith("READY"):
            sys.exit(f"{what}: {first}")
        self.banner = first[6:]

    def _reply(self):
        while True:
            try:
                line = self.out.readline()
            except OSError:              # pty closed: the process has exited
                line = ""
            if not line:
                tail = "\n  ".join(self.noise[-8:])
                sys.exit(f"{self.what} stopped.\n  {tail}")
            line = self.ANSI.sub("", line).strip()
            if line.startswith(("READY", "OK", "D ", "ERR")):
                return line
            if line:
                self.noise.append(line)

    def _send(self, s):
        self.p.stdin.write(s + "\n")
        self.p.stdin.flush()
        r = self._reply()
        if r.startswith("ERR"):
            raise RuntimeError(r[4:])
        return r

    def write(self, length, value):
        self._send(f"W {length} {value:0{length // 4}x}")

    def read(self, length):
        return int(self._send(f"R {length}")[2:], 16) & ((1 << length) - 1)

    def close(self):
        try:
            self.p.stdin.write("Q\n")
            self.p.stdin.flush()
            self.p.wait(timeout=5)
        except Exception:
            self.p.kill()


# --------------------------------------------------------------------------- helpers
def mask(w):
    return (1 << w) - 1


def ext(x, w, signed):
    """Low w bits of x, as the hardware sees them (zero- or sign-extended)."""
    x &= mask(w)
    if signed and x >> (w - 1) & 1:
        x -= 1 << w
    return x


def to_signed(x, w):
    return x - (1 << w) if x >> (w - 1) & 1 else x


def ref_mul(a, b, w, s):
    return ext(a, w, s) * ext(b, w, s)


def ref_div(a, b, w, s):
    A, B = ext(a, w, s), ext(b, w, s)
    if B == 0:
        return (-1 if s else mask(w)), A, True
    if s and A == -(1 << (w - 1)) and B == -1:
        return A, 0, False                       # MIN / -1 wraps
    q = abs(A) // abs(B)
    if (A < 0) != (B < 0):
        q = -q
    return q, A - q * B, False


def parse_int(tok):
    return int(tok.replace("_", ""), 0)


# --------------------------------------------------------------------------- shell
class Shell(cmd.Cmd):
    def __init__(self, link):
        super().__init__()
        self.link = link
        self.tag = 0
        try:
            v = link.read(L_MATMUL)
        except RuntimeError:          # no virtual JTAG instance: the FPGA holds no design
            v = 0
        if (v >> 288) & 0xFFFF == ARITH_ID:
            self.unit = "arith"
        elif (v >> 964) & 0xFFFF == MATMUL_ID:
            self.unit = "matmul"
        else:
            sys.exit("Connected, but no design answers: program the board first\n"
                     "  make board_arith  (mul + div)    or    make board_matmul")
        self.ns = 1000.0 / CLOCK_MHZ[self.unit]
        self.prompt = f"{self.unit}> "
        self.intro = (f"Connected: {link.banner}\n"
                      f"Design   : {'multiplier + divider' if self.unit == 'arith' else 'matrix multiplier'}"
                      f" at {CLOCK_MHZ[self.unit]} MHz.  Type 'help'.")

    # ---- plumbing
    def next_tag(self):
        self.tag = self.tag % 255 + 1
        return self.tag

    def transact(self, length, frame, tag_lsb, busy_bit):
        self.link.write(length, frame)
        for _ in range(200):
            v = self.link.read(length)
            if (v >> tag_lsb) & 0xFF == self.tag and not (v >> busy_bit) & 1:
                return v
        raise RuntimeError("no answer from the design (timeout)")

    def need(self, unit):
        if self.unit != unit:
            print(f"The board holds the {self.unit} design. Quit, then load the other one with:\n"
                  f"  make board_{unit}")
            return False
        return True

    def emptyline(self):
        pass

    def default(self, line):
        print(f"Unknown command: {line.split()[0]}   (type 'help')")

    def onecmd(self, line):
        try:
            return super().onecmd(line)
        except (ValueError, IndexError) as e:
            print(f"Bad arguments: {e}   (type 'help <command>')")
        except RuntimeError as e:
            print(f"Link error: {e}")

    # ---- mul / div
    def arith_op(self, is_div, w, a, b, signed, fast):
        tag = self.next_tag()
        frame = ((b & mask(128)) | (a & mask(128)) << 128 | WSEL[w] << 256 | int(signed) << 259
                 | int(fast) << 260 | int(is_div) << 261 | tag << 264)
        v = self.transact(L_ARITH, frame, 280, 273)
        res, cycles, dz = v & mask(256), (v >> 256) & 0xFFFF, (v >> 272) & 1
        if is_div:
            q, r = res >> 128, res & mask(128)
            return (to_signed(q, 128) if signed else q,
                    to_signed(r, 128) if signed else r, bool(dz)), cycles
        return (to_signed(res, 256) if signed else res), cycles

    def parse_arith(self, arg):
        toks = shlex.split(arg)
        nums, signed, archs = [], False, ["fast", "small"]
        for t in toks:
            tl = t.lower()
            if tl in ("s", "signed"):
                signed = True
            elif tl in ("u", "unsigned"):
                signed = False
            elif tl in ("fast", "small"):
                archs = [tl]
            elif tl == "both":
                archs = ["fast", "small"]
            else:
                nums.append(parse_int(t))
        if len(nums) != 3 or nums[0] not in WSEL:
            raise ValueError("need <width 8|16|32|64|128> <a> <b>")
        w, a, b = nums
        lo, hi = (-(1 << (w - 1)), mask(w - 1)) if signed else (-(1 << (w - 1)), mask(w))
        for x in (a, b):
            if not lo <= x <= hi:
                print(f"  note: {x} does not fit in {w} bits, its low {w} bits are used")
        return w, a, b, signed, archs

    def show_cycles(self, arch, label, cycles, ok):
        print(f"  {arch:5} {label:32} {cycles:4} cycles = {cycles * self.ns:7.0f} ns   "
              f"{'[ok]' if ok else '[WRONG]'}")

    def do_mul(self, arg):
        """mul <width> <a> <b> [s] [fast|small|both]
    Multiply on the FPGA. width 8|16|32|64|128, s = signed (default unsigned),
    numbers in decimal or 0x hex. Runs both architectures unless one is named.
    e.g.  mul 64 -123456789 987654321 s"""
        if not self.need("arith"):
            return
        w, a, b, s, archs = self.parse_arith(arg)
        exp = ref_mul(a, b, w, s)
        print(f"{w}-bit {'signed' if s else 'unsigned'}:  {ext(a, w, s)} x {ext(b, w, s)}")
        print(f"  = {exp}   (0x{exp & mask(2 * w):0{w // 2}x})")
        labels = {"fast": "(Booth + Wallace + Kogge-Stone)", "small": "(shift-add)"}
        for arch in archs:
            got, cyc = self.arith_op(False, w, a, b, s, arch == "fast")
            self.show_cycles(arch, labels[arch], cyc, got == exp)
            if got != exp:
                print(f"        hardware gave {got}")

    def do_div(self, arg):
        """div <width> <a> <b> [s] [fast|small|both]
    Divide a / b on the FPGA: quotient and remainder. Signed division truncates
    toward zero. Division by zero gives quotient all ones, remainder = a.
    e.g.  div 16 -1000 7 s"""
        if not self.need("arith"):
            return
        w, a, b, s, archs = self.parse_arith(arg)
        q, r, dz = ref_div(a, b, w, s)
        print(f"{w}-bit {'signed' if s else 'unsigned'}:  {ext(a, w, s)} / {ext(b, w, s)}")
        print(f"  = {q}  remainder {r}" + ("   (division by zero flagged)" if dz else ""))
        labels = {"fast": "(radix-4, 2 bits/clock)", "small": "(restoring, 1 bit/clock)"}
        for arch in archs:
            got, cyc = self.arith_op(True, w, a, b, s, arch == "fast")
            self.show_cycles(arch, labels[arch], cyc, got == (q, r, dz))
            if got != (q, r, dz):
                print(f"        hardware gave {got[0]} remainder {got[1]} dz={int(got[2])}")

    # ---- matmul
    def matmul_op(self, n, A, B):
        tag = self.next_tag()
        frame = {3: 0, 5: 1, 7: 2}[n] << 784 | tag << 792
        for i in range(n):
            for j in range(n):
                frame |= (A[i][j] & 0xFF) << (392 + (i * 7 + j) * 8)
                frame |= (B[i][j] & 0xFF) << ((i * 7 + j) * 8)
        v = self.transact(L_MATMUL, frame, 956, 948)
        C = [[to_signed((v >> ((i * 7 + j) * 19)) & mask(19), 19) for j in range(n)]
             for i in range(n)]
        return C, (v >> 932) & 0xFFFF

    @staticmethod
    def ref_matmul(A, B):
        n = len(A)
        return [[sum(A[i][k] * B[k][j] for k in range(n)) for j in range(n)] for i in range(n)]

    @staticmethod
    def print_mats(A, B, C):
        n = len(A)
        wa = max(len(str(x)) for r in A + B for x in r) + 1
        wc = max(len(str(x)) for r in C for x in r) + 1
        print(f"  {'A':<{n * wa + 4}}{'B':<{n * wa + 4}}C = A x B")
        for i in range(n):
            ra = "".join(f"{x:>{wa}}" for x in A[i])
            rb = "".join(f"{x:>{wa}}" for x in B[i])
            rc = "".join(f"{x:>{wc}}" for x in C[i])
            mid = " x  " if i == n // 2 else "    "
            eq = " =  " if i == n // 2 else "    "
            print(f"  {ra}{mid}{rb}{eq}{rc}")

    def read_matrix(self, name, n):
        M = []
        for i in range(n):
            while True:
                vals = input(f"  {name} row {i + 1} ({n} numbers, -128..127): ").replace(",", " ").split()
                try:
                    row = [int(x, 0) for x in vals]
                except ValueError:
                    row = []
                if len(row) == n and all(-128 <= x <= 127 for x in row):
                    M.append(row)
                    break
                print("  try again")
        return M

    def do_matmul(self, arg):
        """matmul <3|5|7> [full] [seed=N] | matmul <3|5|7> enter
    Multiply two NxN matrices of 8-bit signed numbers on the FPGA.
    Random entries in -9..9 (readable), 'full' for -128..127,
    'enter' to type both matrices row by row.
    e.g.  matmul 5 seed=7"""
        if not self.need("matmul"):
            return
        toks = shlex.split(arg)
        if not toks or toks[0] not in ("3", "5", "7"):
            raise ValueError("need the size: 3, 5 or 7")
        n, lo, hi, seed, enter = int(toks[0]), -9, 9, None, False
        for t in toks[1:]:
            if t == "full":
                lo, hi = -128, 127
            elif t.startswith("seed="):
                seed = int(t[5:])
            elif t == "enter":
                enter = True
        if enter:
            A, B = self.read_matrix("A", n), self.read_matrix("B", n)
        else:
            rnd = random.Random(seed)
            A = [[rnd.randint(lo, hi) for _ in range(n)] for _ in range(n)]
            B = [[rnd.randint(lo, hi) for _ in range(n)] for _ in range(n)]
        C, cyc = self.matmul_op(n, A, B)
        exp = self.ref_matmul(A, B)
        self.print_mats(A, B, C)
        print(f"  {n}x{n} on the FPGA: {cyc} cycles = {cyc * self.ns:.0f} ns   "
              f"{'[ok] matches Python' if C == exp else '[WRONG]'}")
        if C != exp:
            print("  Python says:")
            for r in exp:
                print("   ", r)

    # ---- regression on the hardware
    def do_test(self, arg):
        """test [count]
    Random regression on the FPGA against Python (default 200 operations):
    mul and div, every width, signed and unsigned, both architectures;
    or random 3x3 / 5x5 / 7x7 products with full-range entries."""
        count = int(arg) if arg.strip() else 200
        rnd = random.Random()
        bad = done = 0
        for i in range(count):
            if self.unit == "arith":
                w = rnd.choice(list(WSEL))
                s = rnd.random() < 0.5
                fast = rnd.random() < 0.5
                a = rnd.getrandbits(w) >> rnd.randrange(w)
                b = rnd.getrandbits(w) >> rnd.randrange(w)
                if rnd.random() < 0.5:
                    got, _ = self.arith_op(False, w, a, b, s, fast)
                    ok, what = got == ref_mul(a, b, w, s), f"mul {w} {a} {b}"
                else:
                    got, _ = self.arith_op(True, w, a, b, s, fast)
                    ok, what = got == ref_div(a, b, w, s), f"div {w} {a} {b}"
                if not ok:
                    print(f"  WRONG: {what} {'s' if s else 'u'} {'fast' if fast else 'small'}")
            else:
                n = rnd.choice((3, 5, 7))
                A = [[rnd.randint(-128, 127) for _ in range(n)] for _ in range(n)]
                B = [[rnd.randint(-128, 127) for _ in range(n)] for _ in range(n)]
                C, _ = self.matmul_op(n, A, B)
                ok = C == self.ref_matmul(A, B)
                if not ok:
                    print(f"  WRONG: {n}x{n} product")
            done += 1
            bad += not ok
            if (i + 1) % 50 == 0 or i + 1 == count:
                print(f"  {i + 1}/{count} done, {bad} wrong", flush=True)
        print(f"{'PASS' if bad == 0 else 'FAIL'}: {done - bad}/{done} correct on the FPGA")

    def do_info(self, arg):
        """info: what the board holds"""
        print(f"Link  : {self.link.banner}")
        print(f"Design: {self.unit}, {CLOCK_MHZ[self.unit]} MHz system clock ({self.ns:.0f} ns per cycle)")
        print("Board : HEX7..4 = low 16 bits of the result, HEX3..0 = cycles, KEY0 = reset")

    def do_quit(self, arg):
        """quit"""
        return True

    do_exit = do_quit

    def do_EOF(self, arg):
        print()
        return True


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--sim", choices=("arith", "matmul"),
                    help="talk to the Icarus simulation of the board top instead of the board")
    ap.add_argument("-c", dest="cmds", action="append", default=[],
                    help="run this command and exit (repeatable)")
    args = ap.parse_args()

    if args.sim:
        vvp = os.path.join("build", f"fpga_{args.sim}.vvp")
        if not os.path.exists(os.path.join(PROJECT, vvp)):
            sys.exit(f"No {vvp}: run 'make sim TEST=fpga_{args.sim}' first (make cli_sim does it)")
        link = Link(["vvp", "-n", vvp, "+stdin"], "simulation")
    else:
        qbin = os.environ.get("QUARTUS_BIN", os.path.expanduser("~/src/Quartus/Installation/quartus/bin"))
        stp = os.path.join(qbin, "quartus_stp")
        if not os.path.exists(stp):
            stp = "quartus_stp"
        print("Opening the JTAG link (quartus_stp)...", flush=True)
        link = Link([stp, "-t", os.path.join(HERE, "jtag_bridge.tcl")], "quartus_stp", use_pty=True)

    try:
        sh = Shell(link)
        if args.cmds:
            print(sh.intro)
            for c in args.cmds:
                print(f"{sh.prompt}{c}")
                sh.onecmd(c)
        else:
            sh.cmdloop()
    except KeyboardInterrupt:
        print()
    finally:
        link.close()


if __name__ == "__main__":
    main()
