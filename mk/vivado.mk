# Vivado flow (FPGA=vivado). One project per test in build/vivado/<test>/.
# Without constraints/<test>.xdc the design is synthesized out of context
# (no pins) with a CLK_PERIOD ns clock on CLK_PORT: good for utilization and
# timing numbers, but 'bit' needs the .xdc with pin assignments.
#
#   SYN_PARAMS = 'N=8 W=4'  parameter (generic) overrides of the synthesis top

VIVADO_DIR    := $(BUILD_DIR)/vivado/$(BUILD_NAME)
VIVADO_ENV    := _JAVA_AWT_WM_NONREPARENTING=1 PATH="$(VIVADO_BIN):$$PATH"
VIVADO_BATCH   = cd $(VIVADO_DIR) && $(VIVADO_ENV) $(VIVADO) -mode batch -notrace \
                 -nojournal -log $(1).log -source $(ROOT)/scripts/vivado/flow.tcl -tclargs $(1)

vivado_%: export V_NAME       = $(TEST)
vivado_%: export V_PART       = $(PART)
vivado_%: export V_RTL        = $(abspath $(RTL_SRCS))
vivado_%: export V_TB         = $(abspath $(TB_SRCS))
vivado_%: export V_TB_TOP     = $(TB_TOP)
vivado_%: export V_SYN_TOP    = $(SYN_TOP)
vivado_%: export V_XDC        = $(abspath $(XDC))
vivado_%: export V_CLK_PORT   = $(CLK_PORT)
vivado_%: export V_CLK_PERIOD = $(CLK_PERIOD)
vivado_%: export V_GENERICS   = $(SYN_PARAMS)
vivado_%: export V_DEFINES    = $(DEFINES)
vivado_%: export V_JOBS       = $(JOBS)
vivado_%: export V_REPORTS    = $(abspath $(REPORT_DIR))

.PHONY: vivado_check vivado_setup vivado_open vivado_synth vivado_impl vivado_bit \
        vivado_program vivado_reports vivado_fpga_clean

vivado_check: check_test
	@test -x "$(VIVADO)" || { echo "Vivado not found at $(VIVADO). Set VIVADO_BIN=..."; exit 1; }
	@mkdir -p $(VIVADO_DIR)

vivado_setup vivado_synth vivado_impl vivado_bit: vivado_%: vivado_check
	$(call VIVADO_BATCH,$*)
	@$(if $(filter-out setup,$*),$(MAKE) --no-print-directory vivado_reports)

vivado_open: vivado_setup
	cd $(VIVADO_DIR) && $(VIVADO_ENV) nohup $(VIVADO) -nojournal -log gui.log $(TEST).xpr >/dev/null 2>&1 &
	@echo "Vivado is starting with $(VIVADO_DIR)/$(TEST).xpr"

vivado_program: vivado_check
	$(call VIVADO_BATCH,program)

# Summary of the newest reports for this test
vivado_reports:
	@ls $(REPORT_DIR)/*_utilization.rpt >/dev/null 2>&1 || { echo "No reports for $(TEST) yet: run 'make synth'"; exit 1; }
	@for stage in synth impl; do \
		u=$(REPORT_DIR)/$${stage}_utilization.rpt; t=$(REPORT_DIR)/$${stage}_timing_summary.rpt; \
		p=$(REPORT_DIR)/$${stage}_timing_paths.rpt; \
		[ -f $$u ] || continue; \
		echo "=== $(PROJECT)/$(TEST): $$stage ($$(date -r $$u '+%F %T'))"; \
		grep -E '^\| (Slice LUTs|CLB LUTs|Slice Registers|CLB Registers|F7 Muxes|Block RAM Tile|DSPs|Bonded IOB) ' $$u \
			| awk -F'|' '{gsub(/ +$$/,"",$$2); if (!seen[$$2]++) printf "  %-22s %s\n", $$2, $$3}'; \
		awk '/Design Timing Summary/{f=1} f&&/^ +-?[0-9.]+ +-?[0-9.]+/{print "  WNS(ns) " $$1 "   TNS(ns) " $$2; exit}' $$t; \
		awk '/^Slack/{s=$$0} /^ +Data Path Delay:/{print "  worst path: " $$4 " data path   (" s ")"; exit}' $$p | sed 's/  */ /g; s/^ /  /'; \
	done
	@echo "Full reports: $(REPORT_DIR)/"

vivado_fpga_clean:
	rm -rf $(BUILD_DIR)/vivado $(REPORT_DIR)
