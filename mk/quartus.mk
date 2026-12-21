# Quartus flow (FPGA=quartus). One project per test in build/quartus/<test>/.
# Needs a synthesis top: SYN_TOP=<module> or SYN_TOP_<test> in the project Makefile.
# Optional constraints/<test>.sdc and constraints/<test>_pins.tcl. Without a
# pin file every port is a virtual pin (fine for resource / Fmax numbers, not
# for a board). A pin file can reuse the board's: see boards/de2_115/.

QUARTUS_DIR := $(BUILD_DIR)/quartus/$(BUILD_NAME)
Q_OUT       := output_files
Q_SOF       := $(Q_OUT)/$(TEST).sof
Q_FLAGS     := --read_settings_files=on --write_settings_files=off
Q_IN         = cd $(QUARTUS_DIR) && PATH="$(QUARTUS_BIN):$$PATH"

quartus_%: export Q_PROJECT  = $(TEST)
quartus_%: export Q_RTL      = $(abspath $(RTL_SRCS))
quartus_%: export Q_FAMILY   = $(FAMILY)
quartus_%: export Q_DEVICE   = $(DEVICE)
quartus_%: export Q_TOP      = $(SYN_TOP)
quartus_%: export Q_SDC      = $(abspath $(SDC))
quartus_%: export Q_PINS     = $(abspath $(PINS_TCL))
quartus_%: export Q_DEFINES  = $(DEFINES)
quartus_%: export Q_GENERICS = $(SYN_PARAMS)
quartus_%: export Q_CLK_PORT   = $(CLK_PORT)
quartus_%: export Q_CLK_PERIOD = $(CLK_PERIOD)
quartus_%: export Q_ROOT       = $(ROOT)

.PHONY: quartus_check quartus_setup quartus_open quartus_synth quartus_impl quartus_bit \
        quartus_program quartus_reports quartus_fpga_clean

quartus_check: check_test
	@test -x "$(QUARTUS_BIN)/quartus_sh" || { echo "Quartus not found in $(QUARTUS_BIN). Set QUARTUS_BIN=..."; exit 1; }
	@test -n "$(SYN_TOP)" || { echo "Quartus needs the top module: SYN_TOP=<module> (or SYN_TOP_$(TEST) in the Makefile)"; exit 1; }
	@mkdir -p $(QUARTUS_DIR)

quartus_setup: quartus_check
	$(Q_IN) quartus_sh -t $(ROOT)/scripts/quartus/setup.tcl

# Opens an existing project as it is (keeps its compilation results);
# creates it first only when there is none
quartus_open: quartus_check
	@test -f $(QUARTUS_DIR)/$(TEST).qpf || $(MAKE) --no-print-directory quartus_setup
	$(Q_IN) nohup quartus $(TEST).qpf >/dev/null 2>&1 &
	@echo "Quartus is starting with $(QUARTUS_DIR)/$(TEST).qpf"

quartus_synth: quartus_setup
	$(Q_IN) quartus_map $(TEST) $(Q_FLAGS)
	@$(MAKE) --no-print-directory quartus_reports

quartus_impl: quartus_synth
	$(Q_IN) quartus_fit $(TEST) $(Q_FLAGS)
	$(Q_IN) quartus_sta $(TEST)
	@$(MAKE) --no-print-directory quartus_reports

quartus_need_pins:
	@test -n "$(PINS_TCL)" || { echo "A bitstream needs pins: add constraints/$(TEST)_pins.tcl (see boards/de2_115/)"; exit 1; }

quartus_bit: quartus_need_pins quartus_impl
	$(Q_IN) quartus_asm $(TEST) $(Q_FLAGS)
	@echo "Bitstream: $(QUARTUS_DIR)/$(Q_SOF)"

quartus_program: quartus_check
	@test -f $(QUARTUS_DIR)/$(Q_SOF) || { echo "No $(QUARTUS_DIR)/$(Q_SOF): run 'make bit' first"; exit 1; }
	$(Q_IN) quartus_pgm -c "$(CABLE)" -m jtag -o "p;$(Q_SOF)"

quartus_reports:
	@mkdir -p $(REPORT_DIR)
	@for f in $(QUARTUS_DIR)/$(Q_OUT)/*.summary; do \
		[ -f "$$f" ] || continue; cp "$$f" $(REPORT_DIR)/; \
		echo "=== $$(basename $$f)"; cat "$$f"; \
	done
	@r=$(QUARTUS_DIR)/$(Q_OUT)/$(TEST).sta.rpt; [ -f $$r ] && awk '/^; Slow 1200mV 85C Model Fmax Summary/{f=1} f&&/MHz/{gsub(/;/," "); print "=== Fmax (slow 85C): " $$1 " " $$2 "  (restricted " $$3 " " $$4 ")  clock " $$5; n++} f&&n&&/^$$/{exit}' $$r || true
	@echo "Full reports: $(QUARTUS_DIR)/$(Q_OUT)/*.rpt"

quartus_fpga_clean:
	rm -rf $(BUILD_DIR)/quartus
