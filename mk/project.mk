# Shared rules for one project. A project Makefile sets a few variables and
# includes this file as its last line:
#
#   TEST ?= my_test                  # default test: tests/my_test.f
#   SYN_TOP_my_test := my_top        # optional synthesis top per test
#   include ../../mk/project.mk
#
# A test is a file list, tests/<name>.f: one source per line, paths relative
# to the project folder, comments with # or //. Files in tb/ or named tb_*
# are the testbench; the rest is the design that gets synthesized.

MK_DIR    := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))
ROOT      := $(abspath $(MK_DIR)/..)
include $(MK_DIR)/config.mk

SHELL := /bin/bash
SIM     := $(strip $(SIM))
FPGA    := $(strip $(FPGA))

PROJECT   := $(notdir $(CURDIR))
BUILD_DIR := build
TESTS     := $(sort $(basename $(notdir $(wildcard tests/*.f))))
TEST      ?= $(firstword $(TESTS))
TEST_FILE := tests/$(TEST).f

# --- File list parsing ------------------------------------------------------
HASH      := \#
F_TOKENS  := $(shell sed -E 's@(//|$(HASH)).*@@' "$(TEST_FILE)" 2>/dev/null)
F_SRCS    := $(filter %.sv %.v %.vhd %.vhdl,$(filter-out -% +%,$(F_TOKENS)))
is_tb      = $(or $(filter tb/%,$(1)),$(filter tb_%,$(notdir $(1))),$(filter %_tb.sv %_tb.v,$(1)))
TB_SRCS   := $(strip $(foreach f,$(F_SRCS),$(if $(call is_tb,$(f)),$(f))))
RTL_SRCS  := $(filter-out $(TB_SRCS),$(F_SRCS))

# Testbench top: the first module declared in the testbench files
ifndef TB_TOP
TB_TOP    := $(if $(TB_SRCS),$(shell sed -nE 's/^[[:space:]]*module[[:space:]]+([A-Za-z_][A-Za-z0-9_$$]*).*/\1/p' $(TB_SRCS) </dev/null | head -n1))
endif
# Synthesis top: SYN_TOP_<test> from the project Makefile, or found by the tool
SYN_TOP   ?= $(SYN_TOP_$(TEST))

# Constraints for this test, if any (pins + clocks)
XDC       ?= $(wildcard constraints/$(TEST).xdc)
SDC       ?= $(wildcard constraints/$(TEST).sdc)
PINS_TCL  ?= $(wildcard constraints/$(TEST)_pins.tcl)

TEST_TARGET ?= sim_all
SYN_PARAMS  ?=
# VARIANT keeps builds of one test with different SYN_PARAMS apart:
# build/<tool>/<test>_<variant>/ and reports/<test>_<variant>/
VARIANT     ?=
BUILD_NAME  := $(TEST)$(if $(strip $(VARIANT)),_$(strip $(VARIANT)))
REPORT_DIR  := reports/$(BUILD_NAME)
PASS_PATTERN ?=

.DEFAULT_GOAL := help
.PHONY: help list info check_test test

help:
	@echo "Project '$(PROJECT)'   (TEST=$(TEST)  SIM=$(SIM)  FPGA=$(FPGA))"
	@echo
	@echo "Simulation"
	@echo "  run           compile and run tests/\$$TEST.f"
	@echo "  sim           compile only"
	@echo "  wave          open the newest waveform in build/ (WAVE=file to choose)"
	@echo "  lint          lint the design files of \$$TEST (verilator)"
	@echo "  sim_all       run every test in tests/"
	@echo "  test          the project's regression ($(TEST_TARGET))"
	@echo "FPGA ($(FPGA))"
	@echo "  setup         create / refresh the tool project for \$$TEST"
	@echo "  open          open it in the GUI"
	@echo "  synth         synthesize, write reports/\$$TEST/"
	@echo "  impl          place and route (+ timing)"
	@echo "  bit           bitstream (needs pin constraints)"
	@echo "  program       program the board with the last bitstream"
	@echo "  reports       print the utilization / timing summary"
	@echo "Other"
	@echo "  list          list the tests"
	@echo "  info          show what \$$TEST resolves to"
	@echo "  clean         remove build/"
	@$(if $(EXTRA_HELP),printf '%s\n' "Project-specific" $(EXTRA_HELP))
	@echo
	@echo "Variables: TEST=<name> SIM=iverilog|verilator FPGA=vivado|quartus"
	@echo "           PARAMS='N=8 W=4' DEFINES='FOO BAR=1' PLUSARGS='+x=1' SYN_TOP=<module>"

list:
	@for t in $(TESTS); do \
		desc=$$(sed -nE '1s/^(#|\/\/)[[:space:]]*//p' tests/$$t.f); \
		printf '  %-26s %s\n' "$$t" "$$desc"; \
	done

info: check_test
	@echo "TEST      $(TEST)  ($(TEST_FILE))"
	@echo "TB_TOP    $(or $(TB_TOP),-  (no testbench: synthesis only))"
	@echo "SYN_TOP   $(or $(SYN_TOP),-  (auto: Vivado find_top))"
	@echo "RTL       $(RTL_SRCS)"
	@echo "TB        $(TB_SRCS)"
	@echo "XDC       $(or $(XDC),-  (none: out-of-context, $(CLK_PERIOD) ns on '$(CLK_PORT)'))"
	@echo "BUILD     $(BUILD_NAME)$(if $(SYN_PARAMS),  (SYN_PARAMS=$(SYN_PARAMS)))  -> $(BUILD_DIR)/$(FPGA)/$(BUILD_NAME)/"

check_test:
	@test -f "$(TEST_FILE)" || { echo "No test '$(TEST)'. Tests in $(PROJECT): $(TESTS)"; exit 1; }

test: $(TEST_TARGET)

$(BUILD_DIR):
	@mkdir -p $@

include $(MK_DIR)/sim.mk
include $(MK_DIR)/vivado.mk
include $(MK_DIR)/quartus.mk

# Tool-independent FPGA targets
.PHONY: setup open synth impl bit program reports fpga_clean clean
setup open synth impl bit program reports fpga_clean: %: $(FPGA)_%

clean:
	rm -rf $(BUILD_DIR)
