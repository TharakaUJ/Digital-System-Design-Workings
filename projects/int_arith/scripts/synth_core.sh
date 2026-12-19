#!/bin/bash
# Per-width core comparison: bash scripts/synth_core.sh <W>
cd "$(dirname "$0")/.."
W=${1:-32}
mkdir -p build
yosys -q -l build/core_$W.log -p "read_verilog -sv rtl/common/ksa.v rtl/common/csa_tree.v rtl/multiplier/mul_booth_csa.v; \
  chparam -set W $W mul_booth_csa; hierarchy -top mul_booth_csa; synth -flatten -top mul_booth_csa; \
  abc -fast -g AND,NAND,OR,NOR,XOR,XNOR,MUX; opt_clean; ltp -noff; tee -o build/core_$W.txt stat" >/dev/null 2>&1
echo "booth_csa W=$W cells=$(grep 'Number of cells' build/core_$W.txt | tail -1 | awk '{print $NF}') depth=$(grep 'Longest topological' build/core_$W.log | tail -1 | sed -E 's/.*length=([0-9]+).*/\1/')"
