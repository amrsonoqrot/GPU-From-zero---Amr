# GPU Build: roadmap

Target board: Basys 3 (Artix-7 XC7A35T: ~20.8k LUTs, 90 DSP48E1, 50 BRAM36).
Language: SystemVerilog. Simulation: Icarus Verilog 12 and Verilator, Python golden models.

Rule: a milestone counts only when its testbench passes. Every claim in a video
or write-up must point at a passing test or a measured number.

Cadence: one ~4-hour session every other day until Feb 7, 2027 (exams end), then review.
Session 1 is Dec 12, 2026. Episodes: aim for two 10-15 min episodes a week plus 2-3 Shorts each,
but only when there is enough real, tested work. If a week only has enough for one, we do one.

## Phase A: matrix-multiply accelerator (sessions 1-16)

| # | Milestone | Session | What gets built | Done when | Board? |
|---|-----------|---------|-----------------|-----------|--------|
| 1 | M0 Foundation + MAC | S1 | Repo layout, Makefile, Q8.8 fixed-point spec, Python golden model, signed MAC unit with saturation | Constrained-random MAC test vs golden model passes | no |
| 2 | M1 Processing element | S2 | PE for an output-stationary systolic array (MAC + pass-through regs), SVA checks | PE test passes | no |
| 3 | M1 | S3 | Synthesis check with Yosys (DSP inference, LUT count), CI workflow file | Yosys report saved, CI script runs locally | no |
| 4 | M2 Systolic array | S4 | 4x4 parameterised systolic array, input skew logic | 4x4 matmul matches Python on random matrices | no |
| 5 | M2 | S5 | Functional coverage (corner values, saturation, zeros), N parameter sweep 2..8 | Coverage goals hit | no |
| 6 | M2 | S6 | Cycle-accurate latency model, waveform captures for episodes | Measured latency = model | no |
| 7 | M3 Memory | S7 | BRAM-inferred matrix buffers A/B/C, dual-port, double buffering | Buffer tests pass | no |
| 8 | M3 | S8 | Data loader that streams buffers into the skew logic | Loader + array test passes | no |
| 9 | M4 Controller | S9 | Control FSM: load, compute, drain, done; formal check of FSM (SymbiYosys) | Formal + sim pass | no |
| 10 | M4 First full matrix | S10 | Tiling for 8x8 and 16x16 on a 4x4 array | 16x16 matmul matches Python | no |
| 11 | M5 Host link | S11 | UART RX/TX (115200), packet protocol | UART loopback test passes | no |
| 12 | M5 | S12 | Python host script, top level, XDC constraints for Basys 3 | Full-system sim: host sends matrices, gets result | **yes**: program board, run host script |
| 13 | M6 Measurement | S13 | Hardware performance counters (cycles, busy, stall) | Counter tests pass | no |
| 14 | M6 | S14 | CPU baseline (numpy + plain C), theoretical peak, results table | Table filled from real runs | **yes**: Vivado timing/utilisation report |
| 15 | M7 Write-up | S15 | Architecture doc + results chapter for the accelerator | Doc reviewed | no |
| 16 | M7 Release | S16 | v1.0 tag, README results, buffer for slippage | All tests green | no |

## Phase B: mini SIMT GPU (sessions 17-40)

| # | Milestone | Sessions | What gets built |
|---|-----------|----------|-----------------|
| 8 | ISA | S17-S19 | GPU ISA spec, Python assembler, Python ISA simulator (golden model for everything after) |
| 9 | One compute unit | S20-S23 | Decode, per-thread register file, SIMD lanes (4-8), ALU on DSPs, load/store |
| 10 | Warps | S24-S26 | Multiple warps, warp scheduler hiding memory latency, formal check of scheduler/arbiter |
| 11 | Divergence | S27-S28 | Branch masks and reconvergence stack |
| 12 | Memory hierarchy | S29-S32 | Shared memory scratchpad, small cache, memory controller with coalescing |
| 13 | Multi-CU + workloads | S33-S36 | 2+ compute units, kernels: matmul, convolution, small MNIST inference; perf counters |
| 14 | Graphics | S37-S40 | VGA 640x480 timing, triangle rasterizer, shaded triangles on a monitor |

Phase B dates past Feb 7 depend on the cadence Amr picks after exams.

## Session calendar (every other day)

Planned dates. Actual dates live in `docs/SESSION_LOG.md`, which is the source of truth for "Day X".
The scheduled run fires on odd days of the month (Dec 13, 15 ... 31, Jan 1, 3 ... 31, Feb 1 ... 7),
so around month ends two sessions can land on back-to-back days.

## Episode plan (long-form, 10-15 min)

| Ep | Working title | Covers | Earliest |
|----|---------------|--------|----------|
| 1 | I'm building a GPU from zero. Here's the plan. (trailer + why GPUs exist) | S1 | after S1 |
| 2 | The one circuit every AI chip is made of (the MAC) | S1-S3 | after S3 |
| 3 | 16 multipliers working in a wave (systolic array) | S4-S6 | after S6 |
| 4 | Feeding the beast: memory is the real bottleneck | S7-S8 | after S8 |
| 5 | It multiplied its first full matrix | S9-S10 | after S10 |
| 6 | Talking to my GPU from my laptop | S11-S12 | after S12 + board run |
| 7 | How fast is it really? Measured vs CPU | S13-S14 | after board numbers |

Two episodes a week needs about 3.5 sessions of real progress a week. Some weeks will only
honestly support one. That gets said in the weekly plan, not hidden.
