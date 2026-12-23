# GPU Build - run `make test` to run every testbench.
SEED ?= 1
IVERILOG = iverilog -g2012 -Wall
PY = python3

.PHONY: test test_mac test_pe test_array sweep timing waves lint synth clean
test: test_mac test_pe test_array

sim/mac_vectors.txt: sw/golden/gen_mac_vectors.py sw/golden/fixed_point.py
	@mkdir -p sim
	$(PY) sw/golden/gen_mac_vectors.py $@ $(SEED) 2000

test_mac: sim/mac_vectors.txt
	$(IVERILOG) -o sim/tb_mac.vvp rtl/mac.sv tb/tb_mac.sv
	vvp -n sim/tb_mac.vvp +VEC=sim/mac_vectors.txt | tee sim/tb_mac.log
	@grep -q "^PASS tb_mac" sim/tb_mac.log

sim/pe_vectors.txt: sw/golden/gen_pe_vectors.py sw/golden/fixed_point.py
	@mkdir -p sim
	$(PY) sw/golden/gen_pe_vectors.py $@ $(SEED) 1500

test_pe: sim/pe_vectors.txt
	$(IVERILOG) -o sim/tb_pe.vvp rtl/mac.sv rtl/pe.sv tb/tb_pe.sv
	vvp -n sim/tb_pe.vvp +VEC=sim/pe_vectors.txt | tee sim/tb_pe.log
	@grep -q "^PASS tb_pe" sim/tb_pe.log

ARRAY_SRC = rtl/mac.sv rtl/pe.sv rtl/skew.sv rtl/systolic_array.sv
test_array:
	@mkdir -p sim
	$(PY) sw/golden/gen_array_vectors.py sim/array_vectors_4.txt 4 $(SEED) 200
	$(IVERILOG) -Ptb_array.N=4 -o sim/tb_array_4.vvp $(ARRAY_SRC) tb/tb_array.sv
	vvp -n sim/tb_array_4.vvp +VEC=sim/array_vectors_4.txt | tee sim/tb_array_4.log
	@grep -q "^PASS tb_array" sim/tb_array_4.log

# S5: run the array test at every size from 2x2 to 8x8
sweep:
	@mkdir -p sim
	@for n in 2 3 4 5 6 7 8; do \
	  $(PY) sw/golden/gen_array_vectors.py sim/array_vectors_$$n.txt $$n $(SEED) 100 > sim/gen_array_$$n.log || exit 1; \
	  $(IVERILOG) -Ptb_array.N=$$n -o sim/tb_array_$$n.vvp $(ARRAY_SRC) tb/tb_array.sv || exit 1; \
	  vvp -n sim/tb_array_$$n.vvp +VEC=sim/array_vectors_$$n.txt > sim/tb_array_$$n.log; \
	  grep "^\[tb_array\]" sim/tb_array_$$n.log; \
	  grep -q "^PASS tb_array" sim/tb_array_$$n.log || exit 1; \
	done; echo "PASS sweep N=2..8"

# S6: the cycle-accurate timing model, and the waveform picture of one small multiply
timing:
	$(PY) sw/golden/array_timing.py 4 4
	$(PY) sw/golden/array_timing.py 8 8

waves:
	@mkdir -p sim docs/results/waves
	$(PY) sw/golden/gen_wave_demo.py sim/wave_demo.txt
	$(IVERILOG) -Ptb_array.N=4 -o sim/tb_array_4.vvp $(ARRAY_SRC) tb/tb_array.sv
	vvp -n sim/tb_array_4.vvp +VEC=sim/wave_demo.txt +WAVES +DEMO | tee sim/wave_demo.log
	@grep -q "^PASS tb_array" sim/wave_demo.log
	$(PY) sw/tools/wave_svg.py sim/tb_array.vcd docs/results/waves/array_4x4.svg

lint:
	verilator --lint-only -Wall rtl/mac.sv
	verilator --lint-only -Wall --top-module pe rtl/mac.sv rtl/pe.sv
	verilator --lint-only -Wall --top-module systolic_array $(ARRAY_SRC)

synth:
	scripts/synth_report.sh

clean:
	rm -rf sim/*.vvp sim/*.vcd sim/*.log sim/*_vectors.txt
