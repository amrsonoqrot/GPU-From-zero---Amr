#!/usr/bin/env bash
# Synthesize each block for the Artix-7 (xc7) with Yosys and print its resource use.
# Usage: scripts/synth_report.sh   (needs yosys). Logs go to sim/synth_*.log
set -euo pipefail
mkdir -p sim
SRC="rtl/mac.sv rtl/pe.sv rtl/skew.sv rtl/systolic_array.sv"
run() {  # name top [N]
  local name=$1 top=$2 chp=""
  [ $# -ge 3 ] && chp="chparam -set N $3 $top;"
  yosys -q -l sim/synth_$name.log \
    -p "read_verilog -sv $SRC; $chp synth_xilinx -flatten -family xc7 -top $top; stat" >/dev/null
  echo "== $name"
  grep -E "^ +(DSP48E1|FD|LUT|CARRY|SRL|MUX|INV)" sim/synth_$name.log \
    | awk '{s[$1]=$2} END {for (k in s) print "   " k, s[k]}' | sort
}
run mac mac
run pe pe
run array_4x4 systolic_array 4
run array_8x8 systolic_array 8
