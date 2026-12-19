# Digital System Design workings: one Makefile for every project in projects/.
#
#   make use P=adders            remember the project (stored in .project)
#   make run TEST=4x8bit_cla_adder
#   make synth FPGA=quartus
#
# Or pass P= each time:  make run P=cpu TEST=pipelined_cpu
# Inside a project folder plain 'make <target>' works too.

SHELL    := /bin/bash
PROJECTS := $(sort $(patsubst projects/%/Makefile,%,$(wildcard projects/*/Makefile)))
P        ?= $(shell cat .project 2>/dev/null)
P        := $(strip $(P))

# Targets handed to projects/$(P)/Makefile; any target not listed here is too
FORWARD  := run sim wave lint sim_all test list info setup open synth impl bit \
            program reports fpga_clean clean

.PHONY: help projects use new test_all clean_all $(FORWARD)
.DEFAULT_GOAL := help

ifeq ($(origin P),command line)
help:
	@$(MAKE) --no-print-directory -C projects/$(P) help
else
help:
	@echo "Projects:$(foreach p,$(PROJECTS), $(p))"
	@echo "Current : $(or $(P),(none) - choose with 'make use P=<project>' or P=<project>)"
	@echo
	@echo "  make use P=<project>      set the current project"
	@echo "  make projects             list projects and their tests"
	@echo "  make new P=<name>         start a new project from the template"
	@echo "  make test_all             every project's regression"
	@echo "  make clean_all            remove every project's build/"
	@echo
	@echo "For the current project:"
	@echo "  run sim wave lint sim_all test list info       simulation  (SIM=iverilog|verilator)"
	@echo "  setup open synth impl bit program reports      FPGA flow   (FPGA=vivado|quartus)"
	@echo "  clean"
	@echo
	@echo "'make help P=<project>' shows that project's variables and extra targets."
endif

projects:
	@for p in $(PROJECTS); do \
		echo "$$p  ($$(sed -n '1s/^# *//p' projects/$$p/Makefile))"; \
		$(MAKE) --no-print-directory -C projects/$$p list; \
	done

use:
	@test -n "$(P)" || { echo "Usage: make use P=<project>  ($(PROJECTS))"; exit 1; }
	@test -f projects/$(P)/Makefile || { echo "No project '$(P)'. Projects: $(PROJECTS)"; exit 1; }
	@echo "$(P)" > .project
	@echo "Current project: $(P)"

new:
	@test -n "$(P)" || { echo "Usage: make new P=<name>"; exit 1; }
	@test ! -e projects/$(P) || { echo "projects/$(P) already exists"; exit 1; }
	cp -r templates/project projects/$(P)
	find projects/$(P) -type f -exec sed -i 's/__NAME__/$(P)/g' {} +
	for f in $$(find projects/$(P) -name '*__NAME__*'); do mv "$$f" "$${f//__NAME__/$(P)}"; done
	@echo "$(P)" > .project
	@echo "Created projects/$(P) and made it current. Try: make run"

test_all:
	@fail=""; for p in $(PROJECTS); do \
		echo "############################## $$p"; \
		$(MAKE) --no-print-directory -C projects/$$p test || fail="$$fail $$p"; \
	done; echo; echo "Failed projects:$${fail:- none}"; test -z "$$fail"

clean_all:
	@for p in $(PROJECTS); do $(MAKE) --no-print-directory -C projects/$$p clean; done

define check_project
	@test -n "$(P)" || { echo "No project chosen: make use P=<project> or add P=<project>. Projects: $(PROJECTS)"; exit 1; }
	@test -f projects/$(P)/Makefile || { echo "No project '$(P)'. Projects: $(PROJECTS)"; exit 1; }
endef

$(FORWARD):
	$(check_project)
	@$(MAKE) --no-print-directory -C projects/$(P) $@

# Project-specific targets (e.g. 'make refcheck P=fp_unit')
.DEFAULT:
	$(check_project)
	@$(MAKE) --no-print-directory -C projects/$(P) $@
