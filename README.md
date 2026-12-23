# Building a GPU from Zero

A matrix-multiply accelerator, growing into a small SIMT GPU, in SystemVerilog for the Basys 3 (Artix-7) FPGA.
Every block ships with a Python golden model and a self-checking, constrained-random testbench, and nothing is marked done until its tests pass.

## Status
| Milestone | Status |
|-----------|--------|
| M0 Foundation + MAC unit | ✅ passing in simulation |
| M1 Processing element + synthesis check | ✅ passing in simulation, synthesised with Yosys |
| M2 Systolic array (4x4, sizes 2..8 tested) | ✅ passing in simulation, synthesised with Yosys, timing matches the cycle-accurate model |
| M3 Memory buffers | next |
| M4 Controller + first full matrix | planned |
| M5 UART host link (first run on the board) | planned |
| M6 Measured performance | planned |

## Results so far
| Block | Test cycles | Mismatches | DSP48E1 | FF | LUT |
|-------|-------------|------------|---------|----|-----|
| MAC (Q8.8, saturating) | 21,435 | 0 | 1 | 35 | 64 |
| Processing element | 14,319 | 0 | 1 | 67 | 64 |
| Systolic array 4x4 | 200 matmuls | 0 | 16 | 862 | 1,024 |
| Systolic array 8x8 | 100 matmuls | 0 | 64 | 3,934 | 4,096 |

**Timing:** every accumulator write of every PE lands on the exact cycle the Python timing model predicts (`make timing`), at every size from 2x2 to 8x8. One 4x4 multiply with K = 4 takes 11 cycles and keeps the multipliers busy 36% of the time; the rest is filling and draining the array ([details](docs/results/TIMING.md)).

![One 4x4 matrix multiply in simulation](docs/results/waves/array_4x4.svg)

Resource numbers are Yosys estimates for the Artix-7 ([details](docs/results/SYNTH.md)). No clock speed
is claimed until Vivado timing is run. Nothing has run on the board yet.

## Run the tests
```
sudo apt-get install iverilog verilator   # once
make test
make lint
make sweep   # array test at every size 2x2..8x8
make timing  # cycle-accurate timing model of the array
make waves   # waveform picture of one small multiply (docs/results/waves/)
make synth   # needs yosys
```

## Layout
`rtl/` hardware, `tb/` testbenches, `sw/golden/` Python reference models (values and timing), `sw/tools/` helpers, `docs/` roadmap, log, explainers, `sim/` outputs.
