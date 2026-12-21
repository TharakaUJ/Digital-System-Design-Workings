# Demo script (about 15-20 minutes)

Run everything from `projects/int_arith/` (or from the repository root with `P=int_arith`).

## Before the demo (the day before)
```
make test          # all regressions pass (cores + board tops through the JTAG link)
make impl_all      # every Quartus project built (slow: matmul and the fast multiplier)
make summary       # reports/summary.md: the results table
make fpga_bits     # both board bitstreams (slow)
```
Then try the board once: plug the USB-Blaster into the board's BLASTER port, power on, set the
RUN/PGM switch to RUN, check `jtagconfig` lists it, `make board_arith` (loads the design and opens the command line).
If `jtagconfig` says "JTAG chain broken" after the board was replugged or power-cycled, restart
the JTAG server: `pkill -x jtagd`, then `jtagconfig` again (it starts a fresh one).
Leave `build/` in place: `make open` and `make reports` then work instantly during the demo.
Close other programs; GTKWave and Quartus open in their own windows.

## 1. The task and the structure (1 min)
Show `docs/task.jpeg`, then the layout in `README.md`: common blocks (own Kogge-Stone
adder, CSA tree, Booth recoder), two architectures each for the multiplier and the divider,
and the matrix multiplier built from the same Booth core. No library or IP core is used in the
arithmetic (the board tops add only the vendor JTAG port hook, section 7), and
`*` / `/` appear in the RTL only in constant width / index arithmetic such as
`ops[(3*g+1)*W +: W]` (evaluated at elaboration, no hardware). Quartus confirms it:
"Embedded Multiplier 9-bit elements: 0" in every report.

## 2. Correctness (2 min)
```
make test
```
3,640 multiplications, 3,640 divisions (both architectures, 5 widths, signed and unsigned,
corner cases + random) and 4,410 matrix elements, each checked against a reference model.

## Simplest version (any time)
```
make demo TEST=simple_mul8       # one per width: simple_mul8/16/32/64/128
make demo TEST=simple_div64      #                simple_div8/16/32/64/128
make demo TEST=simple_div64 ARCH=small    # each shows one design: fast (default) or small
make demo TEST=simple_matmul
```
Each is a short testbench whose values sit in a "CHANGE THESE" block at the bottom of
`tb/tb_simple_*.v`: one line per operation (signed, a, b), or the matrices element by
element. Change a line, run the command again, and it prints the results (checked against
Verilog's own `*` and `/`), ends with ALL CORRECT, and opens the waveform.

## 3. Multiplier: latency (3 min)
```
make demo TEST=mul
```
The terminal prints every case in decimal with the cycle count of both architectures. In GTKWave
(press *Zoom Fit* in the toolbar):
- **FAST** group: `done1` rises 2 cycles after `start` at every width.
- **SMALL** group: `cnt` counts down one multiplier bit per clock; `done0` comes after w+2 cycles
  (10 for 8-bit, 130 for 128-bit).

Then take numbers from the examiner:
```
make calc TEST=mul W=64 SIGNED=1 A=-123456789 B=987654321
```

## 4. Divider (2 min)
```
make demo TEST=div
```
Radix-4 retires 2 quotient bits per clock (`dig`, `ge1..ge3` are the three parallel comparisons),
restoring 1 bit per clock: 65 against 129 cycles at 128 bits. The demo also shows divide by zero
(`div_by_zero`, quotient all ones, remainder = dividend) and the signed overflow -128 / -1.
```
make calc TEST=div W=16 SIGNED=1 A=-1000 B=7
```

## 5. Matrix multiplier (2 min)
```
make demo TEST=matmul
```
A 3x3, a 5x5 and a 7x7 product enter on three consecutive clocks and leave on three consecutive
clocks: latency 3, throughput 1 matrix per clock. `make calc TEST=matmul N=7 SEED=42` for another.

## 6. Cost against performance (3 min)
```
make summary
make open TEST=mul ARCH=fast        # Quartus GUI: Compilation Report, RTL Viewer
make open TEST=mul ARCH=small
```
Use the table to argue the choice: the fast multiplier costs ~16x the LEs (35,676 against 2,198)
and runs at half the clock, yet a 128-bit product takes 47 ns against 1,406 ns (~30x). The radix-4
divider costs ~1.23x the LEs for ~1.7x less time (905 against 1,503 ns). The fast multiplier is
the critical path (42 MHz), so it is also the first thing to pipeline if Fmax matters. In Quartus show
Tools > Netlist Viewers > RTL Viewer and the Timing Analyzer's worst path.

## 7. On the FPGA (4 min)
```
make board_arith       # = make program TEST=fpga_arith, then make cli
arith> mul 128 0xffffffffffffffffffffffffffffffff 0xffffffffffffffffffffffffffffffff
arith> div 64 -9000000000000000000 1000000007 s
arith> mul <examiner's numbers>
arith> test 500
```
The board computes, counts the cycles on the chip (also on HEX3..0) and Python checks every answer.
The cycle counts are the same as in simulation: fast multiplier 2, shift-add w+2, radix-4 w/2+1,
restoring w+1. `test 500` is a random regression running on the real hardware.
```
make board_matmul      # = make program TEST=fpga_matmul, then make cli
matmul> matmul 7
matmul> matmul 3 enter        # let the examiner type the matrices
matmul> test 100
```
How it talks to the PC: `quartus_stp` shifts command frames into the chip over JTAG
(`scripts/jtag_bridge.tcl`); `rtl/fpga/jtag_link.v` is our own shift register, protocol and
clock-domain crossing. The only vendor part is `sld_virtual_jtag`, the connection to the JTAG port.

If the board misbehaves on the day: `make cli_sim UNIT=arith` (or `UNIT=matmul`) gives the same
command line against the simulated board top.

## Questions to expect
- *Why Booth radix-4?* Halves the partial products (W/2+1 instead of W).
- *Why a Wallace/CSA tree?* Reduction depth grows as log1.5(N) instead of N.
- *Why Kogge-Stone?* log2(W) carry levels, the minimum, at the cost of more wiring.
- *Why does Fmax drop for the fast multiplier?* All of the multiplication happens in one cycle;
  pipelining the CSA tree would raise Fmax at the cost of latency in cycles and registers.
- *How does the width setting work?* `width_sel` takes the low w bits and zero- or sign-extends
  them; the sequential cores also run only w iterations, so smaller widths finish sooner.
- *Why two bitstreams?* Fast multiplier (36k LEs) + matmul (74k LEs) do not fit together in 114k.
- *Why 25 MHz for mul/div?* The fast multiplier closes at 42 MHz; 50 MHz / 2 with a flip-flop
  avoids a PLL (vendor IP).
- *How is the JTAG clock crossed?* A toggle through a 3-flop synchronizer; the data is stable
  long before the toggle arrives, and every response carries the command's tag.
- *Matmul with less area?* Time-multiplex N or N^2 multipliers (N^2 or N cycles per matrix).
