# Icarus Verilog flow for the FP unit.
#   make test                 lint + full regression over several DIV_STEPS
#   make sim DIV_STEPS=4      one configuration
#   make refcheck             validate the Python reference against the host FPU
#   make clean

IVERILOG  ?= iverilog
VVP       ?= vvp
PYTHON    ?= python3

DIV_STEPS ?= 2
COUNT     ?= 100000
SEED      ?= 1
CONFIGS   ?= 1 2 3 4 13 26

BUILD   := build
RTL     := $(wildcard rtl/*.sv)
VECTORS := $(BUILD)/vectors_$(SEED)_$(COUNT).txt

.PHONY: all lint vectors sim test refcheck clean
all: test

$(BUILD):
	mkdir -p $(BUILD)

vectors: $(VECTORS)
$(VECTORS): scripts/gen_vectors.py scripts/fpref.py | $(BUILD)
	$(PYTHON) scripts/gen_vectors.py --count $(COUNT) --seed $(SEED) --out $@

lint:
	$(IVERILOG) -g2012 -Wall -tnull rtl/*.sv
	@command -v verilator >/dev/null && verilator --lint-only -Wall -Wno-DECLFILENAME \
		-Wno-UNUSED --top-module fp_unit_top rtl/*.sv || true

sim: $(VECTORS)
	$(IVERILOG) -g2012 -Wall -Ptb_fp_unit.DIV_STEPS=$(DIV_STEPS) \
		-o $(BUILD)/sim_$(DIV_STEPS).vvp tb/tb_fp_unit.sv $(RTL)
	$(VVP) -n $(BUILD)/sim_$(DIV_STEPS).vvp +vectors=$(VECTORS) | tee $(BUILD)/sim_$(DIV_STEPS).log
	@grep -q "RESULT: PASS" $(BUILD)/sim_$(DIV_STEPS).log

test: lint
	@for c in $(CONFIGS); do $(MAKE) --no-print-directory sim DIV_STEPS=$$c || exit 1; done
	@echo "ALL CONFIGURATIONS PASSED"

refcheck: $(VECTORS)
	gcc -O0 -frounding-math -o $(BUILD)/check_ref scripts/check_ref.c -lm
	$(BUILD)/check_ref $(VECTORS)

clean:
	rm -rf $(BUILD)
