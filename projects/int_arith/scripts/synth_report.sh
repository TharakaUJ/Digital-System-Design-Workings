#!/bin/bash
# Generic-gate synthesis with Yosys: cell count (cost) and longest topological
# path (logic depth, a technology-independent proxy for the critical path).
# Usage: bash scripts/synth_report.sh   -> results in build/synth_*.log, summary printed
cd "$(dirname "$0")/.."
COMMON="rtl/common/ksa.v rtl/common/csa_tree.v rtl/common/width_decode.v rtl/common/ext128.v"
MUL="rtl/multiplier/mul_booth_csa.v rtl/multiplier/mul_seq.v rtl/multiplier/mul_top.v"
DIV="rtl/divider/div_restoring.v rtl/divider/div_radix4.v rtl/divider/div_top.v"
MAT="rtl/matmul/matmul.v"
mkdir -p build
run() {  # name top params files
  local name=$1 top=$2 par=$3; shift 3
  yosys -q -l build/synth_$name.log -p "read_verilog -sv $* ; \
     $par hierarchy -check -top $top ; synth -flatten -top $top ; \
     abc -fast -g AND,NAND,OR,NOR,XOR,XNOR,MUX ; opt_clean ; ltp -noff ; tee -o build/stat_$name.txt stat" >/dev/null 2>&1
  local cells=$(grep "Number of cells" build/stat_$name.txt | tail -1 | awk '{print $NF}')
  local ff=$(grep -E "\\\$_DFF" build/stat_$name.txt | awk '{s+=$NF} END{print s+0}')
  local depth=$(grep -E "Longest topological path" build/synth_$name.log | tail -1 | sed -E 's/.*length=([0-9]+).*/\1/')
  printf "%-22s cells=%-8s flops=%-6s logic_depth=%s\n" "$name" "$cells" "$ff" "$depth"
}
run mul_seq_128    mul_top "chparam -set ARCH 0 mul_top;" $COMMON $MUL
run mul_booth_128  mul_top "chparam -set ARCH 1 mul_top;" $COMMON $MUL
run div_restor_128 div_top "chparam -set ARCH 0 div_top;" $COMMON $DIV
run div_radix4_128 div_top "chparam -set ARCH 1 div_top;" $COMMON $DIV
run matmul_dw8     matmul  "chparam -set DW 8 matmul;"    $COMMON $MUL $MAT
