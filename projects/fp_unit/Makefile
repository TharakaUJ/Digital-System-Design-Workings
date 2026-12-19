# Configurable IEEE-754 binary32 add / sub / mul / div unit
TEST ?= fp_unit
FPGA ?= quartus
# Icarus 13 rejects the enum assignments at rtl/fp_mul.sv:32 and rtl/fp_div.sv:44
# ("requires an explicit cast"); Verilator accepts them.
SIM  ?= verilator

SYN_TOP_fp_unit := fp_unit_top

DIV_STEPS ?= 2
COUNT     ?= 100000
SEED      ?= 1
CONFIGS   ?= 1 2 3 4 13 26

PARAMS       ?= DIV_STEPS=$(DIV_STEPS)
SYN_PARAMS   ?= DIV_STEPS=$(DIV_STEPS)
VECTORS      := build/vectors_$(SEED)_$(COUNT).txt
PLUSARGS     ?= +vectors=$(VECTORS)
PASS_PATTERN := RESULT: PASS
TEST_TARGET  := regress

EXTRA_HELP := "  vectors       generate random test vectors (COUNT=, SEED=)" \
              "  regress       lint + run over every DIV_STEPS in CONFIGS" \
              "  refcheck      check the Python reference against the host FPU"

include ../../mk/project.mk

.PHONY: vectors regress refcheck
vectors: $(VECTORS)
$(VECTORS): scripts/gen_vectors.py scripts/fpref.py | $(BUILD_DIR)
	$(PYTHON) scripts/gen_vectors.py --count $(COUNT) --seed $(SEED) --out $@

run: $(VECTORS)

regress: lint
	@for c in $(CONFIGS); do \
		echo "=============================== DIV_STEPS=$$c"; \
		$(MAKE) --no-print-directory run DIV_STEPS=$$c || exit 1; \
	done
	@echo "ALL CONFIGURATIONS PASSED"

refcheck: $(VECTORS)
	gcc -O0 -frounding-math -o $(BUILD_DIR)/check_ref scripts/check_ref.c -lm
	$(BUILD_DIR)/check_ref $(VECTORS)
