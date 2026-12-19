# Digital System Design Workings

Designs for the Digital System Design course at the University of Moratuwa, Sri Lanka,
and a few side projects. Each project is self-contained in `projects/`; one shared make
system simulates them (Icarus Verilog / Verilator) and builds them for an FPGA
(Vivado for the Basys3, Quartus for the DE2-115).

## Projects

| Project | What | Default FPGA |
|---|---|---|
| [`adders`](projects/adders) | Assignment 1: ripple-carry, pipelined, carry-lookahead, Brent-Kung and FP adders | Vivado |
| [`cpu`](projects/cpu) | single-cycle and pipelined CPUs | Vivado |
| [`riscv_cfi`](projects/riscv_cfi) | RISC-V control-flow integrity FSM (LFX mentorship challenge) | Vivado |
| [`fp_unit`](projects/fp_unit) | configurable IEEE-754 binary32 add / sub / mul / div unit | Quartus |
| [`int_arith`](projects/int_arith) | individual project: 8..128-bit multiplier and divider, 3x3/5x5/7x7 matrix multiplier | Quartus |

## Layout

| Path | What |
|---|---|
| `projects/<p>/rtl/` | the design |
| `projects/<p>/tb/` | testbenches |
| `projects/<p>/tests/<test>.f` | a test: a file list (design + testbench), paths relative to the project |
| `projects/<p>/constraints/` | optional per-test `.xdc` (Vivado), `.sdc` and `_pins.tcl` (Quartus) |
| `projects/<p>/Makefile` | default test, synthesis tops, project-only targets |
| `projects/<p>/build/`, `reports/` | generated (simulation, tool projects, reports) |
| `mk/` | the shared make rules: `config.mk` (tool paths, boards), `sim.mk`, `vivado.mk`, `quartus.mk` |
| `scripts/vivado/`, `scripts/quartus/` | Tcl that creates the tool projects and runs the flows |
| `boards/de2_115/` | DE2-115 pin table (`pins.tcl`) and clock constraints |
| `templates/project/` | what `make new` copies |

## Usage

```sh
make                         # help
make projects                # every project and its tests
make use P=int_arith         # pick a project (remembered in .project)

make list                    # its tests
make run TEST=div            # simulate one test   (SIM=verilator to switch simulator)
make wave                    # open the newest waveform in GTKWave
make lint                    # Verilator lint of the design files
make test                    # the project's regression
make info                    # what the test resolves to (files, tops, constraints)

make setup                   # create / refresh the FPGA tool project for TEST
make open                    # ... and open it in the GUI
make synth                   # synthesis + utilization / timing summary
make impl                    # place and route + timing (Fmax)
make bit                     # bitstream (needs pin constraints)
make program                 # program the board with the last bitstream
make reports                 # print the summary again

make new P=my_design         # start a new project from the template
make test_all                # every project's regression
make clean / clean_all
```

Any target also takes `P=<project>` (`make run P=cpu TEST=pipelined_cpu`), and inside a
project folder plain `make <target>` works the same. `make help P=<project>` lists the
project's variables and extra targets (e.g. `refcheck` in `fp_unit`, `yosys_report` in
`int_arith`).

### Switches

| Variable | Meaning |
|---|---|
| `TEST=<name>` | which `tests/<name>.f` |
| `SIM=iverilog\|verilator` | simulator |
| `FPGA=vivado\|quartus` | FPGA tool (per-project default above) |
| `PARAMS='N=8'` / `DEFINES='X'` / `PLUSARGS='+a=1'` | testbench parameters, macros, run-time args |
| `SYN_TOP=<module>` / `SYN_PARAMS='N=8'` | synthesis top and its parameters |
| `PART=`, `FAMILY=`, `DEVICE=`, `CABLE=` | target device (Basys3 `xc7a35tcpg236-1`, DE2-115 `EP4CE115F29C7`) |
| `CLK_PORT=clk CLK_PERIOD=10.000` | clock used when a test has no constraints file |
| `VIVADO_BIN=`, `QUARTUS_BIN=` | tool locations (defaults in `mk/config.mk`) |

### FPGA flow without a board

Without constraints a test is still synthesized and timed: Vivado runs out of context
(no I/O buffers), Quartus makes every port except the clock a virtual pin, and both put a
`CLK_PERIOD` ns clock on `CLK_PORT`. That gives resource and Fmax numbers even for
128-bit designs with more ports than the FPGA has pins. `bit` refuses until the test has
pin constraints.

### Running on the DE2-115

1. Write a wrapper top that uses the board's port names (`CLOCK_50`, `KEY`, `SW`, `LEDR`,
   `LEDG`, `HEX0`..`HEX7`) and add it to a test, e.g. `tests/demo.f`.
2. `constraints/demo_pins.tcl` with one line:
   `source [file join $::env(Q_ROOT) boards de2_115 pins.tcl]`
3. `cp boards/de2_115/board.sdc projects/<p>/constraints/demo.sdc`
4. `make bit TEST=demo SYN_TOP=<wrapper>` (or set `SYN_TOP_demo` in the Makefile), then
   `make program TEST=demo`.

## Tools

Icarus Verilog (>= 12), Verilator 5, GTKWave, Python 3; Vivado 2024.2 and/or Quartus Prime
Lite 25.1. Yosys only for `int_arith`'s `yosys_report`.
