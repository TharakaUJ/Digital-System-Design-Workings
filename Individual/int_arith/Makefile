# Integer arithmetic project - simulation & synthesis
IVERILOG ?= iverilog
VVP      ?= vvp
COMMON   = rtl/common/ksa.v rtl/common/csa_tree.v rtl/common/width_decode.v rtl/common/ext128.v
MUL      = rtl/multiplier/mul_booth_csa.v rtl/multiplier/mul_seq.v rtl/multiplier/mul_top.v
DIV      = rtl/divider/div_restoring.v rtl/divider/div_radix4.v rtl/divider/div_top.v
MAT      = rtl/matmul/matmul.v

all: sim_mul sim_div sim_matmul

build:
	mkdir -p build

sim_mul: build
	$(IVERILOG) -g2012 -o build/mul.vvp $(COMMON) $(MUL) tb/tb_mul.v
	$(VVP) build/mul.vvp

sim_div: build
	$(IVERILOG) -g2012 -o build/div.vvp $(COMMON) $(DIV) tb/tb_div.v
	$(VVP) build/div.vvp

sim_matmul: build
	$(IVERILOG) -g2012 -o build/matmul.vvp $(COMMON) $(MUL) $(MAT) tb/tb_matmul.v
	$(VVP) build/matmul.vvp

synth:
	bash scripts/synth_report.sh

clean:
	rm -rf build
