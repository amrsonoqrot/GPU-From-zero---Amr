# Building a GPU from Zero

A matrix-multiply accelerator, growing into a small SIMT GPU, in SystemVerilog for the Basys 3 (Artix-7) FPGA.
Every block ships with a Python golden model and a self-checking, constrained-random testbench, and nothing is marked done until its tests pass.

## Status
| Milestone | Status |
|-----------|--------|
| M0 Foundation + MAC unit | ✅ passing in simulation |
| M1 Processing element | next |
| M2 4x4 systolic array | planned |
| M3 Memory buffers | planned |
| M4 Controller + first full matrix | planned |
| M5 UART host link (first run on the board) | planned |
| M6 Measured performance | planned |

No hardware results yet. Every number in this README will come from a real test or measurement.

## Run the tests
```
sudo apt-get install iverilog verilator   # once
make test
make lint
```

## Layout
`rtl/` hardware, `tb/` testbenches, `sw/golden/` Python reference models, `docs/` roadmap, log, explainers, `sim/` outputs.
