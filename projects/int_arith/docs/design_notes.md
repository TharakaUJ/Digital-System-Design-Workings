# Design notes

## Architectures investigated

| Block | Option | Idea | Latency | Logic |
|---|---|---|---|---|
| Multiplier | Shift-add (sequential) | 1 adder, 1 multiplier bit / clock | w+2 cycles | smallest |
| Multiplier | Radix-4 Booth + Wallace + Kogge-Stone | w/2 partial products, log-depth tree | 1 pass (2 cycles with I/O regs) | large |
| Divider | Radix-2 restoring | 1 subtract / quotient bit | w+1 cycles | smallest |
| Divider | Radix-4 | 3 parallel compares (D,2D,3D), 2 bits / clock | w/2+1 cycles | +50% |
| Matrix | Fully parallel, N^3 multipliers, CSA-tree per output | 1 matrix / clock | 3 cycles | very large |

Choice: **performance** -> Booth/CSA multiplier, radix-4 divider, parallel matmul.
**cost** -> shift-add multiplier, restoring divider. Both are selectable with `ARCH`.

## FPGA results (Quartus Prime 25.1 Lite, Cyclone IV E EP4CE115F29C7, `make impl_all` / `make summary`)

| Design | Architecture | Logic elements | Registers | Fmax (MHz) | Cycles 8-bit | Cycles 128-bit | Latency 128-bit (ns) |
|---|---|---|---|---|---|---|---|
| mul_fast | Booth radix-4 + Wallace + Kogge-Stone | 35,676 | 515 | 42.22 | 2 | 2 | 47.4 |
| mul_small | shift-add, 1 bit/clock | 2,198 | 657 | 92.45 | 10 | 130 | 1406.2 |
| div_fast | radix-4, 2 bits/clock | 3,022 | 658 | 71.84 | 5 | 65 | 904.8 |
| div_small | restoring radix-2, 1 bit/clock | 2,450 | 529 | 85.83 | 9 | 129 | 1503.0 |
| matmul | 343 Booth 8x8 + CSA trees, DW=8 | 73,830 | 7208 | 85.14 | 3 | 3 | 35.2 |

Fmax is the restricted Fmax of the slow 1200 mV 85 C model. Every port except clk is a virtual pin.
No embedded (DSP) multipliers are used in any configuration: all logic is in LEs.

- Multiplier: the fast version costs ~16x the LEs and has half the Fmax, but finishes a 128-bit
  product in 47 ns against 1,406 ns (~30x), and accepts a new operation every clock.
- Divider: radix-4 costs ~1.23x the LEs, has ~16% lower Fmax, and is ~1.7x faster in ns
  (905 against 1,503 ns at 128 bits).
- Matrix: 7x7 in 3 clocks at 85 MHz (35 ns latency, 11.7 ns per matrix in a stream); 65% of the device.

## Measured results (Yosys generic gates, `abc -fast`, flattened 128-bit run-time configurable tops)

| Design | Cells | Flops | Longest path (gate levels) | Cycles @128 bit | Gate-levels x cycles |
|---|---|---|---|---|---|
| mul_seq | 6,472 | 657 | 28 | 130 | ~3,640 |
| mul_booth_csa | 113,403 | 515 | 52 | 2 | ~104 |
| div_restoring | 7,059 | 529 | 29 | 129 | ~3,740 |
| div_radix4 | 11,140 | 658 | 38 | 65 | ~2,470 |
| matmul (DW=8, 7x7 frame) | 205,029 | 949 | 23 | 2 (1 matrix/clock) | ~46 per matrix |

(The Yosys matmul row predates the input register stage, now latency 3.)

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

## Board demo (DE2-115, JTAG command line)
Two bitstreams, since the fast multiplier and the matrix multiplier do not fit together:

| Bitstream | Contents | Logic elements | System clock | Slack (slow 85C) |
|---|---|---|---|---|
| fpga_arith | mul fast + small, div fast + small, JTAG link, display | 42,547 (37%) | 25 MHz (CLOCK_50 / 2) | +7.3 ns (Fmax 30.6 MHz) |
| fpga_matmul | matmul DW=8, JTAG link, display | 75,367 (66%) | 50 MHz | +4.7 ns (Fmax 65.5 MHz) |

The link (`rtl/fpga/jtag_link.v`) is a shift register on the virtual JTAG port: IR 1 writes a
command frame, IR 2 reads a response frame. A toggle synchronizer crosses from the JTAG clock to
the system clock; frames carry a tag so the PC knows which answer it has. The board top counts the
cycles from start to done on the chip, so the latency shown by `make cli` is measured, not computed.
The only vendor component is `sld_virtual_jtag` (the JTAG port hook); in simulation
`tb/sld_virtual_jtag_sim.v` stands in for it, and `make cli_sim` runs the same CLI against the RTL.
