# Configurable 32-bit FP unit (backup implementation)

IEEE 754-2008 binary32 add / sub / mul / div, written from scratch (no IP, no
libraries). The assignment brief is in `docs/assignment.md`.

## Interface (`rtl/fp_unit_top.sv`)

| port | meaning |
|---|---|
| `start` | pulse for one cycle while `busy` is low; inputs are captured |
| `operation` | 0 ADD, 1 SUB, 2 MUL, 3 DIV |
| `rnd_mode` | 0 RNE, 1 RTZ, 2 RDN (toward -inf), 3 RUP (toward +inf) |
| `a`, `b` | operands |
| `result`, `flags` | `flags = {invalid, div-by-zero, overflow, underflow, inexact}` |
| `valid` | one-cycle pulse, `result`/`flags` hold until the next result |
| `busy` | high while an operation is in flight (a `start` then is ignored) |

Configuration: parameter `DIV_STEPS` (default 2) = quotient bits retired per
clock. Fewer steps means a shorter critical path and less logic; more steps
means fewer cycles.

## Latency (cycles from the start cycle to the `valid` cycle)

| op | cycles |
|---|---|
| NaN / Inf operands, zero operand of mul/div | 1 |
| ADD, SUB | 4 |
| MUL | 3 |
| DIV | 2 + ceil(26 / DIV_STEPS) (default 15) |

A subnormal operand of MUL/DIV adds one cycle per bit it needs shifted to be
normalised (at most 23). These numbers are asserted by the testbench.

## Structure

| file | role |
|---|---|
| `fp_unit_top.sv` | handshake, op select, result registers |
| `fp_special.sv` | NaN / Inf / zero cases, answered in one cycle |
| `fp_addsub.sv` | 3-stage: order + exponent diff, align + add, normalise |
| `fp_mul.sv` | 24x24 multiply, 1-bit-per-cycle normalise of subnormal operands |
| `fp_div.sv` | restoring radix-2, `DIV_STEPS` bits per cycle |
| `fp_round.sv` | shared: denormalise, round, pack, overflow, OF/UF/NX flags |
| `fp_rshift.sv` | right shift with sticky, used for alignment and denormalise |

Add, mul and div each produce an unrounded `{sign, exponent, 24-bit mantissa,
guard, sticky}`; one `fp_round` serves all three. The datapaths only ever see
finite operands (and non-zero for mul/div), which keeps them free of special
cases. Data registers have no reset; only control state does.

Conventions: tininess is detected after rounding (same as x86 SSE and RISC-V);
a generated NaN is `0x7FC00000`; an input NaN is quieted and propagated, first
operand first; an exact zero sum is +0 (-0 under RDN).

## Testing

```
make test                  # lint + regression for DIV_STEPS = 1 2 3 4 13 26
make run DIV_STEPS=3 COUNT=300000 SEED=7
make refcheck              # reference model vs the host CPU's FPU
make synth                 # Quartus (DE2-115); FPGA=vivado for the Basys3
```

Needs `verilator`, `python3`, `gcc`. Icarus Verilog 13 rejects two enum
assignments (`rtl/fp_mul.sv:32`, `rtl/fp_div.sv:44`), so this project
defaults to `SIM=verilator`.

* `scripts/fpref.py` is an exact reference (Fraction arithmetic, one rounding)
  covering all rounding modes and flags; it shares no algorithm with the RTL.
* `scripts/check_ref.c` replays the vectors on the host's IEEE hardware
  (`fesetround`, `fetestexcept`) to validate that reference: 0 mismatches.
* `scripts/gen_vectors.py` emits every pair of 31 special values (zeros,
  subnormal and normal boundaries, +-1 +- ulp, max, Inf, quiet/signalling NaN)
  x 4 ops x 4 rounding modes, plus random vectors from scenarios aimed at
  alignment, cancellation, subnormals, underflow/overflow, exact results and
  ties.
* `tb/tb_fp_unit.sv` checks every vector (result and flags, bit exact) while
  scrambling all inputs and asserting `start` during the operation, and checks
  latency, `busy`/`valid` shape, back-to-back start, result hold and reset
  mid-operation.

Not done: Vivado/yosys synthesis, so there are no LUT/Fmax numbers yet.
