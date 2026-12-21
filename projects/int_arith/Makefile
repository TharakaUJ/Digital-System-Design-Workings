# Individual project: configurable 8..128-bit integer multiplier and divider,
# 3x3 / 5x5 / 7x7 matrix multiplier. Synthesis target: DE2-115 (Quartus).
# 'make program' with no TEST loads a board design: UNIT=arith (mul + div,
# the default) or UNIT=matmul.
UNIT ?= arith
ifneq ($(filter program,$(MAKECMDGOALS)),)
  ifeq ($(origin TEST),undefined)
    TEST := fpga_$(UNIT)
  endif
endif
TEST ?= mul
FPGA ?= quartus

SYN_TOP_mul    := mul_top
SYN_TOP_div    := div_top
SYN_TOP_matmul := matmul
SYN_TOP_fpga_arith  := fpga_arith_top
SYN_TOP_fpga_matmul := fpga_matmul_top

# Architecture of mul / div:  ARCH=fast (performance) | ARCH=small (cost).
# Each one gets its own Quartus project: build/quartus/<test>_<arch>/
ARCH ?= fast
ARCH_fast  := 1
ARCH_small := 0
ifneq ($(filter mul div,$(TEST)),)
  ifeq ($(ARCH_$(ARCH)),)
    $(error ARCH must be fast or small)
  endif
  VARIANT    := $(ARCH)
  SYN_PARAMS := ARCH=$(ARCH_$(ARCH))
endif
# Simple demos (simple_mul8 .. simple_div128) show one design: the ARCH in the
# testbench file, or ARCH=fast|small given on the command line.
ifneq ($(filter simple_mul% simple_div%,$(TEST)),)
  ifeq ($(origin ARCH),command line)
    ifeq ($(ARCH_$(ARCH)),)
      $(error ARCH must be fast or small)
    endif
    PARAMS += ARCH=$(ARCH_$(ARCH))
  endif
endif

# Only the two board designs have real pins and the JTAG link; the mul / div /
# matmul builds are size and Fmax measurements (virtual pins), useless on the board.
ifneq ($(filter program,$(MAKECMDGOALS)),)
  ifeq ($(filter fpga_arith fpga_matmul,$(TEST)),)
    $(error TEST=$(TEST) is a size/Fmax build with no board pins. Load a board design: \
      make program  (mul + div)   or   make program UNIT=matmul)
  endif
endif

# Demo simulation inputs (see 'make demo' / 'make calc')
W      ?= 32
SIGNED ?= 0
N      ?= 3
WAVE ?= $(wildcard build/$(TEST).vcd)
CALC_ARGS = +calc +w=$(W) +signed=$(SIGNED) $(if $(A),+a=$(A)) $(if $(B),+b=$(B)) +n=$(N) $(if $(SEED),+seed=$(SEED))

# Every FPGA configuration, for synth_all / impl_all / summary
CONFIGS := mul:fast mul:small div:fast div:small matmul:-

EXTRA_HELP := \
  "FPGA board demo over JTAG (DE2-115, USB-Blaster)" \
  "  fpga_bits     build both bitstreams: fpga_arith (mul + div) and fpga_matmul (long)" \
  "  board_arith   load the mul + div design onto the board, then open the command line" \
  "  board_matmul  load the matrix design onto the board, then open the command line" \
  "  program       only load a design onto the board: mul + div, or UNIT=matmul" \
  "  cli           only open the command line (to whatever the board holds): mul / div / matmul / test" \
  "  cli_sim       the same command line against the simulated board top (UNIT=arith|matmul)" \
  "Simulation demo" \
  "  demo          short readable run with waveform, then open GTKWave   (TEST=mul|div|matmul)" \
  "  calc          one operation of your choice + waveform:" \
  "                  make calc TEST=mul W=32 SIGNED=1 A=-1234 B=5678" \
  "                  make calc TEST=div W=16 A=1000 B=7" \
  "                  make calc TEST=matmul N=5 [SEED=7]      (random NxN matrices)" \
  "  impl_all      synth + fit + timing of all five configurations (long: matmul/mul fast)" \
  "  synth_all     synthesis only of all five configurations" \
  "  summary       table of LEs / registers / Fmax / latency from the Quartus reports" \
  "  yosys_report  generic-gate area / logic depth of every core (Yosys, ~10 min)" \
  "  yosys_core    Booth core alone at one width: make yosys_core W=32" \
  "  ARCH=fast|small   mul/div architecture for setup/open/synth/impl/reports (default fast)"

include ../../mk/project.mk

.PHONY: demo calc synth_all impl_all summary

demo:
	@$(MAKE) --no-print-directory run PLUSARGS="+demo"
	@$(MAKE) --no-print-directory wave WAVE=$(BUILD_DIR)/$(TEST).vcd

calc:
	@$(MAKE) --no-print-directory run PLUSARGS="$(CALC_ARGS)"
	@$(MAKE) --no-print-directory wave WAVE=$(BUILD_DIR)/$(TEST).vcd

define each_config
	@for c in $(CONFIGS); do t=$${c%%:*}; a=$${c##*:}; [ "$$a" = - ] && a=fast; \
		echo "################ $$t ($$a)"; \
		$(MAKE) --no-print-directory $(1) TEST=$$t ARCH=$$a FPGA=quartus || exit 1; \
	done
endef

synth_all:
	$(call each_config,synth)
	@$(MAKE) --no-print-directory summary

impl_all:
	$(call each_config,impl)
	@$(MAKE) --no-print-directory summary

summary:
	@bash scripts/quartus_summary.sh | tee reports/summary.md

# Technology-independent comparison with Yosys (generic gates, logic depth)
.PHONY: yosys_report yosys_core
yosys_report yosys_core: YOSYS_OK = $(shell command -v yosys)
yosys_report:
	@test -n "$(YOSYS_OK)" || { echo "yosys is not installed (pacman -S yosys)"; exit 1; }
	bash scripts/synth_report.sh
yosys_core:
	@test -n "$(YOSYS_OK)" || { echo "yosys is not installed (pacman -S yosys)"; exit 1; }
	bash scripts/synth_core.sh $(W)

# FPGA board demo over JTAG
.PHONY: fpga_bits cli cli_sim board_arith board_matmul
fpga_bits:
	@$(MAKE) --no-print-directory bit TEST=fpga_arith
	@$(MAKE) --no-print-directory bit TEST=fpga_matmul

board_arith board_matmul: board_%:
	@$(MAKE) --no-print-directory program TEST=fpga_$*
	@$(MAKE) --no-print-directory cli

cli:
	@PATH="$(QUARTUS_BIN):$$PATH" QUARTUS_BIN="$(QUARTUS_BIN)" $(PYTHON) scripts/fpga_cli.py

cli_sim:
	@$(MAKE) --no-print-directory sim TEST=fpga_$(UNIT) >/dev/null
	@$(PYTHON) scripts/fpga_cli.py --sim $(UNIT)
