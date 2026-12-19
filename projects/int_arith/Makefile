# Individual project: configurable 8..128-bit integer multiplier and divider,
# 3x3 / 5x5 / 7x7 matrix multiplier. Demo board: DE2-115 (Quartus).
TEST ?= mul
FPGA ?= quartus

SYN_TOP_mul    := mul_top
SYN_TOP_div    := div_top
SYN_TOP_matmul := matmul

EXTRA_HELP := "  yosys_report  generic-gate area / logic depth of every core (Yosys, ~10 min)" \
              "  yosys_core    Booth core alone at one width: make yosys_core W=32"

include ../../mk/project.mk

.PHONY: yosys_report yosys_core
yosys_report:
	bash scripts/synth_report.sh

W ?= 32
yosys_core:
	bash scripts/synth_core.sh $(W)
