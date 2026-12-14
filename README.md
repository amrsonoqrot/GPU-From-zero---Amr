# Building a GPU from Zero

A matrix-multiply accelerator, growing into a small SIMT GPU, in SystemVerilog for the Basys 3 (Artix-7) FPGA.
Every block ships with a Python golden model and a self-checking, constrained-random testbench, and nothing is marked done until its tests pass.

## Status
| Milestone | Status |
|-----------|--------|
| M0 Foundation + MAC unit | ✅ passing in simulation |
| M1 Processing element + synthesis check | ✅ passing in simulation, synthesised with Yosys |
| M2 4x4 systolic array | next |
| M3 Memory buffers | planned |
| M4 Controller + first full matrix | planned |
| M5 UART host link (first run on the board) | planned |
| M6 Measured performance | planned |

## Results so far
| Block | Test cycles | Mismatches | DSP48E1 | FF | LUT |
|-------|-------------|------------|---------|----|-----|
| MAC (Q8.8, saturating) | 21,435 | 0 | 1 | 35 | 64 |
| Processing element | 14,319 | 0 | 1 | 67 | 64 |

Resource numbers are Yosys estimates for the Artix-7 ([details](docs/results/SYNTH.md)). No clock speed
is claimed until Vivado timing is run. Nothing has run on the board yet.

## Run the tests
```
sudo apt-get install iverilog verilator   # once
make test
make lint
make synth   # needs yosys
```

## Layout
`rtl/` hardware, `tb/` testbenches, `sw/golden/` Python reference models, `docs/` roadmap, log, explainers, `sim/` outputs.
