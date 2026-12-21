# Simulation with Icarus Verilog or Verilator (SIM=iverilog | verilator).
#   PARAMS   = 'NAME=VALUE ...'  testbench parameter overrides
#   DEFINES  = 'NAME[=VALUE] ...'
#   PLUSARGS = '+name=value ...' passed to the simulation at run time
# The simulation runs in the project folder, so a testbench writes its
# waveform with $dumpfile("build/<name>.vcd").

PARAMS   ?=
DEFINES  ?=
PLUSARGS ?=
SIM_LOG  := $(BUILD_DIR)/$(TEST).log

IVERILOG_FLAGS  ?= -g2012
VERILATOR_FLAGS ?= --binary --timing --trace -Wno-fatal -Wno-lint -Wno-style -Wno-MULTITOP

ifeq ($(SIM),iverilog)
  SIM_OUT  := $(BUILD_DIR)/$(TEST).vvp
  SIM_CMD   = $(IVERILOG) $(IVERILOG_FLAGS) $(addprefix -D,$(DEFINES)) \
              $(addprefix -P$(TB_TOP).,$(PARAMS)) -s $(TB_TOP) -o $(SIM_OUT) -c $(TEST_FILE)
  EXEC_CMD  = $(VVP) -n $(SIM_OUT) $(PLUSARGS)
else ifeq ($(SIM),verilator)
  SIM_OBJ  := $(BUILD_DIR)/$(TEST)_obj
  SIM_CMD   = $(VERILATOR) $(VERILATOR_FLAGS) $(addprefix -D,$(DEFINES)) \
              $(addprefix -G,$(PARAMS)) --top-module $(TB_TOP) -Mdir $(SIM_OBJ) -f $(TEST_FILE)
  EXEC_CMD  = ./$(SIM_OBJ)/V$(TB_TOP) $(PLUSARGS)
else
  $(error Unsupported SIM '$(SIM)'. Use SIM=iverilog or SIM=verilator)
endif

.PHONY: sim run wave lint sim_all check_tb

check_tb: check_test
	@test -n "$(TB_TOP)" || { echo "Test '$(TEST)' has no testbench (synthesis only)"; exit 1; }

sim: check_tb | $(BUILD_DIR)
	$(SIM_CMD)

# Output goes to the terminal and build/<test>.log. With PASS_PATTERN set,
# the run fails unless the log contains it.
run: sim
	@set -o pipefail; $(EXEC_CMD) 2>&1 | tee $(SIM_LOG)
	@$(if $(PASS_PATTERN),grep -q "$(PASS_PATTERN)" $(SIM_LOG) || { echo "FAIL: '$(PASS_PATTERN)' not in $(SIM_LOG)"; exit 1; })

# Newest waveform unless WAVE=... is given
WAVE ?= $(shell ls -t $(BUILD_DIR)/*.vcd $(BUILD_DIR)/*.fst 2>/dev/null | head -n1)
wave:
	@test -n "$(WAVE)" || { echo "No waveform in $(BUILD_DIR)/. Run 'make run' first."; exit 1; }
	@echo "Opening $(WAVE)"
	@gtkw=$$(ls "$(basename $(WAVE)).gtkw" "waves/$(notdir $(basename $(WAVE))).gtkw" 2>/dev/null | head -n1); \
	if [ -n "$$gtkw" ]; then \
		echo "Layout  $$gtkw"; $(GTKWAVE) "$(WAVE)" "$$gtkw" >/dev/null 2>&1 & \
	else \
		$(GTKWAVE) "$(WAVE)" >/dev/null 2>&1 & \
	fi

lint: check_test
	$(VERILATOR) --lint-only -Wall -Wno-fatal -Wno-DECLFILENAME -Wno-UNUSED -Wno-MULTITOP \
		$(if $(SYN_TOP),--top-module $(SYN_TOP)) $(addprefix -D,$(DEFINES)) $(RTL_SRCS)

# Every test with a testbench; keeps going and prints a summary
sim_all:
	@pass=""; fail=""; \
	for t in $(TESTS); do \
		if ! sed -E 's@(//|#).*@@' tests/$$t.f | grep -qE '(^|/)tb(_|/)|_tb\.s?v'; then \
			echo "--- $$t: no testbench, skipped"; continue; fi; \
		echo "=============================== $$t ($(SIM))"; \
		if $(MAKE) --no-print-directory run TEST=$$t SIM=$(SIM); then pass="$$pass $$t"; \
		else fail="$$fail $$t"; fi; \
	done; \
	echo; echo "PASS:$${pass:- none}"; echo "FAIL:$${fail:- none}"; \
	test -z "$$fail"
