# Tool locations and board defaults shared by every project.
# Override any of these on the command line, in the environment, or in a
# project's Makefile (before it includes mk/project.mk).

# --- Simulation -------------------------------------------------------------
SIM        ?= iverilog
# SIM: iverilog | verilator
IVERILOG   ?= iverilog
VVP        ?= vvp
VERILATOR  ?= verilator
GTKWAVE    ?= gtkwave
PYTHON     ?= python3

# --- FPGA -------------------------------------------------------------------
FPGA       ?= vivado
# FPGA: vivado | quartus

# Vivado: Basys3 (Artix-7 35T)
VIVADO_BIN ?= $(HOME)/src/Vivado/2024.2/bin
VIVADO     ?= $(VIVADO_BIN)/vivado
PART       ?= xc7a35tcpg236-1
JOBS       ?= $(shell nproc 2>/dev/null || echo 4)

# Quartus: DE2-115 (Cyclone IV E)
QUARTUS_BIN ?= $(HOME)/src/Quartus/Installation/quartus/bin
FAMILY      ?= Cyclone IV E
DEVICE      ?= EP4CE115F29C7
CABLE       ?= USB-Blaster

# Used when a test has no constraints file: a clock on CLK_PORT, so synthesis
# and implementation still report timing (Fmax).
CLK_PORT   ?= clk
CLK_PERIOD ?= 10.000
