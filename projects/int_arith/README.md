# Configurable Integer Multiplier, Divider and Matrix Multiplier (Verilog, from scratch)

No vendor/IP libraries. Only plain operators (`+ - & | ^ ?:`) and our own Kogge-Stone adder,
CSA tree and Booth recoder are used. `*` and `/` appear only in testbench reference models.

## Layout
```
rtl/common/      ksa.v (Kogge-Stone adder)  csa_tree.v (Wallace/CSA)  width_decode.v  ext128.v
rtl/multiplier/  mul_booth_csa.v (fast core)  mul_seq.v (small core)  mul_top.v (configurable top)
rtl/divider/     div_radix4.v (fast)  div_restoring.v (small)  div_top.v (configurable top)
rtl/matmul/      matmul.v  (3x3 / 5x5 / 7x7, fully parallel)
tb/              tb_mul.v  tb_div.v  tb_matmul.v   (self-checking)
scripts/         synth_report.sh  synth_core.sh    (Yosys area / logic depth)
tests/           mul.f  div.f  matmul.f            (file lists: make run TEST=<name>)
docs/            design_notes.md  task.jpeg (assignment)
```

## Run
```
make run TEST=mul     # also TEST=div, TEST=matmul; needs Icarus Verilog
make test             # all three
make synth TEST=div   # Quartus, DE2-115 (default FPGA for this project)
make impl  TEST=div   # + fit and timing: Fmax in the summary
make yosys_report     # generic-gate area / depth with Yosys (about 10 min, 128-bit Booth)
```

The assignment slide is `docs/task.jpeg`. Without pin constraints every port
except `clk` is a virtual pin, so the 128-bit tops fit for resource and Fmax
numbers. For the board demo add a wrapper top on the DE2-115 switches / keys /
HEX displays and `constraints/<test>_pins.tcl`, `constraints/<test>.sdc`
(see `templates/project/constraints/README.md` and `boards/de2_115/`), then
`make bit` and `make program`.

```
```

## Interfaces
**mul_top #(ARCH)**  `start, width_sel[2:0], is_signed, a[127:0], b[127:0] -> busy, done, product[255:0]`
**div_top #(ARCH)**  `start, width_sel, is_signed, dividend, divisor -> busy, done, quotient, remainder, div_by_zero`
width_sel: 0=8, 1=16, 2=32, 3=64, 4=128 bit. Operands use the low `w` bits; results are zero/sign extended.
ARCH=1 is the performance version, ARCH=0 the minimum-logic version.
Divide by zero: quotient = all ones, remainder = dividend. Signed MIN/-1 wraps, remainder 0.
**matmul #(DW)**  `in_valid, size_sel (0:3x3 1:5x5 2:7x7), a_flat, b_flat -> out_valid, c_flat`
Element (i,j) is at `flat[(i*7+j)*DW +: DW]`; results are `2*DW+3` bits wide.
