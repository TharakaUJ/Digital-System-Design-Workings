#!/bin/bash
# Quartus results of every configuration as a markdown table:
# logic elements, registers, Fmax (slow 85C corner) and latency in cycles / ns.
# Usage: bash scripts/quartus_summary.sh   (run 'make impl_all' first)
cd "$(dirname "$0")/.."

# name|test|architecture|cycles@8bit|cycles@128bit
CONFIGS=(
  "mul_fast|mul|Booth radix-4 + Wallace + Kogge-Stone|2|2"
  "mul_small|mul|shift-add, 1 bit/clock|10|130"
  "div_fast|div|radix-4, 2 bits/clock|5|65"
  "div_small|div|restoring radix-2, 1 bit/clock|9|129"
  "matmul|matmul|343 Booth 8x8 + CSA trees, DW=8|3|3"
)

num() { sed -E 's/[^0-9.]//g'; }

echo "| Design | Architecture | Logic elements | Registers | Fmax (MHz) | Cycles 8-bit | Cycles 128-bit | Latency 128-bit (ns) |"
echo "|---|---|---|---|---|---|---|---|"
for c in "${CONFIGS[@]}"; do
  IFS="|" read -r name test arch c8 c128 <<<"$c"
  dir=build/quartus/$name/output_files
  fit=$dir/$test.fit.summary map=$dir/$test.map.summary sta=$dir/$test.sta.rpt
  if [ -f "$fit" ]; then
    le=$(grep -m1 'Total logic elements' "$fit" | sed -E 's/.*: *([0-9,]+).*/\1/')
    regs=$(grep -m1 'Total registers' "$fit" | awk -F: '{print $2}' | num)
  elif [ -f "$map" ]; then
    le="$(grep -m1 'Total logic elements' "$map" | sed -E 's/.*: *([0-9,]+).*/\1/') (synth only)"
    regs=$(grep -m1 'Total registers' "$map" | awk -F: '{print $2}' | num)
  else
    echo "| $name | $arch | not built | | | $c8 | $c128 | |"; continue
  fi
  fmax=""
  [ -f "$sta" ] && fmax=$(awk '/^; Slow 1200mV 85C Model Fmax Summary/{f=1} f&&/MHz/{split($0,a,";"); print a[3]; exit}' "$sta" | num)
  if [ -n "$fmax" ]; then
    lat=$(awk -v c="$c128" -v f="$fmax" 'BEGIN{printf "%.1f", c*1000/f}')
  else
    fmax="-"; lat="-"
  fi
  echo "| $name | $arch | $le | $regs | $fmax | $c8 | $c128 | $lat |"
done
echo
echo "Device EP4CE115F29C7 (Cyclone IV E, 114,480 LEs). Fmax: restricted, slow 1200mV 85C model."
echo "Every port except clk is a virtual pin, so the numbers are for the core alone."
echo "matmul: 1 matrix per clock (fully pipelined); mul_fast also accepts a new operation every clock."
