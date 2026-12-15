# GPU Build - run `make test` to run every testbench.
SEED ?= 1
IVERILOG = iverilog -g2012 -Wall
PY = python3

.PHONY: test test_mac test_pe test_array lint synth clean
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

lint:
	verilator --lint-only -Wall rtl/mac.sv
	verilator --lint-only -Wall --top-module pe rtl/mac.sv rtl/pe.sv
	verilator --lint-only -Wall --top-module systolic_array $(ARRAY_SRC)

synth:
	scripts/synth_report.sh

clean:
	rm -rf sim/*.vvp sim/*.vcd sim/*.log sim/*_vectors.txt
