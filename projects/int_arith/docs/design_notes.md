# Design notes

## Architectures investigated

| Block | Option | Idea | Latency | Logic |
|---|---|---|---|---|
| Multiplier | Shift-add (sequential) | 1 adder, 1 multiplier bit / clock | w+2 cycles | smallest |
| Multiplier | Radix-4 Booth + Wallace + Kogge-Stone | w/2 partial products, log-depth tree | 1 pass (2 cycles with I/O regs) | large |
| Divider | Radix-2 restoring | 1 subtract / quotient bit | w+1 cycles | smallest |
| Divider | Radix-4 | 3 parallel compares (D,2D,3D), 2 bits / clock | w/2+1 cycles | +50% |
| Matrix | Fully parallel, N^3 multipliers, CSA-tree per output | 1 matrix / clock | 2 cycles | very large |

Choice: **performance** -> Booth/CSA multiplier, radix-4 divider, parallel matmul.
**cost** -> shift-add multiplier, restoring divider. Both are selectable with `ARCH`.

## Measured results (Yosys generic gates, `abc -fast`, flattened 128-bit run-time configurable tops)

| Design | Cells | Flops | Longest path (gate levels) | Cycles @128 bit | Gate-levels x cycles |
|---|---|---|---|---|---|
| mul_seq | 6,472 | 657 | 28 | 130 | ~3,640 |
| mul_booth_csa | 113,403 | 515 | 52 | 2 | ~104 |
| div_restoring | 7,059 | 529 | 29 | 129 | ~3,740 |
| div_radix4 | 11,140 | 658 | 38 | 65 | ~2,470 |
| matmul (DW=8, 7x7 frame) | 205,029 | 949 | 23 | 2 (1 matrix/clock) | ~46 per matrix |

Booth core only (combinational, per width): W=8: 581 cells/depth 23, W=16: 2,200/31, W=32: 8,020/36, W=64: 29,767/44.
Depth grows ~logarithmically, area ~quadratically (partial products ~ W^2).

Caveats: logic depth is a technology-independent proxy, not nanoseconds. The `+`/`-` operators in the
sequential cores are mapped by the synthesis tool (not hand-built), so their depth depends on the tool;
on an FPGA they use fast carry chains. Booth tops have 128-bit run-time width muxing; a fixed-width build is smaller.

## Verification
Directed corner cases plus 300 random operand pairs per (width, signed) configuration, 5 widths x 2 modes,
both architectures compared against a reference model in the testbench:
multiplier 3,640 tests / 0 errors; divider 3,640 tests / 0 errors; matmul 4,410 element checks / 0 errors.

## Matmul trade-off
343 Booth multipliers for 7x7 gives the highest throughput. If area is the constraint, time-multiplex
N or N^2 multipliers (N^3/N cycles) at the cost of latency; the same `mul_booth_csa` can be reused.
