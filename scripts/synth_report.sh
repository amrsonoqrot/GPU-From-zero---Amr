#!/usr/bin/env bash
# Synthesize each block for the Artix-7 with Yosys and print its resource use.
# Usage: scripts/synth_report.sh   (needs yosys)
set -euo pipefail
mkdir -p sim
for top in mac pe; do
  yosys -q -l sim/synth_$top.log \
    -p "read_verilog -sv rtl/mac.sv rtl/pe.sv; synth_xilinx -flatten -family xc7 -top $top; stat" >/dev/null
  echo "== $top"
  grep -E "^ +(DSP48E1|FD|LUT|CARRY|SRL|MUX|INV)" sim/synth_$top.log || true
done
