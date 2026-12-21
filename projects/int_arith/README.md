# Configurable Integer Multiplier, Divider and Matrix Multiplier (Verilog, from scratch)

No vendor/IP libraries in the arithmetic. Only plain operators (`+ - & | ^ ?:`) and our own Kogge-Stone adder,
CSA tree and Booth recoder are used. `*` and `/` appear only in testbench reference models.

## Layout
```
rtl/common/      ksa.v (Kogge-Stone adder)  csa_tree.v (Wallace/CSA)  width_decode.v  ext128.v
rtl/multiplier/  mul_booth_csa.v (fast core)  mul_seq.v (small core)  mul_top.v (configurable top)
rtl/divider/     div_radix4.v (fast)  div_restoring.v (small)  div_top.v (configurable top)
rtl/matmul/      matmul.v  (3x3 / 5x5 / 7x7, fully parallel)
rtl/fpga/        jtag_link.v  fpga_arith_top.v  fpga_matmul_top.v  board_io.v  (DE2-115 board demo)
tb/              tb_mul.v  tb_div.v  tb_matmul.v   (self-checking; +demo / +calc modes)
                 tb_simple_mul<W>.v  tb_simple_div<W>.v  (W = 8, 16, 32, 64, 128)  tb_simple_matmul.v
                                                       (short demos, easy to edit)
                 tb_fpga_arith.v  tb_fpga_matmul.v  sld_virtual_jtag_sim.v  (board tops + JTAG link)
constraints/     fpga_arith / fpga_matmul: .sdc clocks and _pins.tcl (DE2-115)
waves/           mul.gtkw  div.gtkw  matmul.gtkw (GTKWave layouts)
scripts/         fpga_cli.py + jtag_bridge.tcl (board command line)  quartus_summary.sh (FPGA table)
                 synth_report.sh  synth_core.sh (Yosys)
tests/           mul.f  div.f  matmul.f  fpga_arith.f  fpga_matmul.f   (make run TEST=<name>)
docs/            design_notes.md  demo.md  task.jpeg (assignment)
```

## Run
```
make test                              # full regression of all three (Icarus Verilog)
make run  TEST=mul                     # one regression: TEST=mul | div | matmul

make demo TEST=simple_mul8             # simplest demo, one per width: simple_mul8 .. simple_mul128,
make demo TEST=simple_mul8 ARCH=small  #   one design per run: ARCH=fast (default) or small
make demo TEST=simple_div32            #   simple_div8 .. simple_div128, simple_matmul
                                       #   edit the values in tb/tb_simple_*.v; prints results + opens GTKWave
make demo TEST=mul                     # readable cases + waveform, opens GTKWave
make calc TEST=mul W=64 SIGNED=1 A=-123456789 B=987654321
make calc TEST=div W=16 SIGNED=1 A=-1000 B=7
make calc TEST=matmul N=5 SEED=3
make wave TEST=div                     # reopen the last waveform (layout from waves/)

make impl TEST=mul ARCH=small          # Quartus synth + fit + timing, one configuration
make open TEST=mul ARCH=small          # open that project in the Quartus GUI
make reports TEST=div ARCH=fast        # print its summary again
make impl_all                          # all five configurations (mul/div x fast/small, matmul)
make summary                           # LE / register / Fmax / latency table -> reports/summary.md
```
ARCH=fast is the performance architecture, ARCH=small the minimum-logic one (mul and div only).
Each configuration has its own Quartus project in `build/quartus/<test>_<arch>/` (matmul:
`build/quartus/matmul/`). From the repository root the same targets work with `P=int_arith`.
`docs/demo.md` is a step-by-step demo script.

Every port except `clk` is a virtual pin in these five builds, so the 128-bit tops fit and the
numbers are for the cores alone.

## On the board (DE2-115, over the USB-Blaster JTAG cable)
```
make fpga_bits                         # both bitstreams (once; matmul takes ~30 min)
make board_arith                       # load mul + div (all four cores, 25 MHz) + open the command line
  arith> mul 64 -123456789 987654321 s
  arith> div 16 -1000 7 s
  arith> test 500                      # random regression on the chip, checked by Python
make board_matmul                      # load the matrix multiplier (50 MHz) + open the command line
  matmul> matmul 7
  matmul> matmul 3 enter               # type the matrices in
make cli_sim UNIT=arith                # same command line against the simulated board top
```
`scripts/fpga_cli.py` sends each operation over JTAG through `quartus_stp` (`scripts/jtag_bridge.tcl`),
the board computes it and measures the cycles on the chip, and Python checks the answer.
The link (`rtl/fpga/jtag_link.v`) is our own shift register, protocol and clock crossing; the only
vendor part is `sld_virtual_jtag`, the hook into the chip's JTAG port. HEX3..0 shows the cycle
count, HEX7..4 the low 16 bits of the result, KEY0 resets.

## Interfaces
**mul_top #(ARCH)**  `start, width_sel[2:0], is_signed, a[127:0], b[127:0] -> busy, done, product[255:0]`
**div_top #(ARCH)**  `start, width_sel, is_signed, dividend, divisor -> busy, done, quotient, remainder, div_by_zero`
width_sel: 0=8, 1=16, 2=32, 3=64, 4=128 bit. Operands use the low `w` bits; results are zero/sign extended.
ARCH=1 is the performance version, ARCH=0 the minimum-logic version.
Divide by zero: quotient = all ones, remainder = dividend. Signed MIN/-1 wraps, remainder 0.
**matmul #(DW)**  `in_valid, size_sel (0:3x3 1:5x5 2:7x7), a_flat, b_flat -> out_valid, c_flat`
Element (i,j) is at `flat[(i*7+j)*DW +: DW]`; results are `2*DW+3` bits wide.
