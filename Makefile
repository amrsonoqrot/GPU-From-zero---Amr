# GPU Build - run `make test` to run every testbench.
SEED ?= 1
IVERILOG = iverilog -g2012 -Wall
PY = python3

.PHONY: test test_mac lint clean
test: test_mac

sim/mac_vectors.txt: sw/golden/gen_mac_vectors.py sw/golden/fixed_point.py
	@mkdir -p sim
	$(PY) sw/golden/gen_mac_vectors.py $@ $(SEED) 2000

test_mac: sim/mac_vectors.txt
	$(IVERILOG) -o sim/tb_mac.vvp rtl/mac.sv tb/tb_mac.sv
	vvp -n sim/tb_mac.vvp +VEC=sim/mac_vectors.txt | tee sim/tb_mac.log
	@grep -q "^PASS tb_mac" sim/tb_mac.log

lint:
	verilator --lint-only -Wall rtl/mac.sv

clean:
	rm -rf sim/*.vvp sim/*.vcd sim/*.log sim/*_vectors.txt
