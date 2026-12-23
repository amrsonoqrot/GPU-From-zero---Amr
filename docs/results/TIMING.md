# Timing of the systolic array (Session 6)

`sw/golden/array_timing.py` is a cycle-accurate model of when things happen in `rtl/systolic_array.sv`.
The array testbench watches every PE's accumulator and checks the hardware against it.

## The model
A slice (one column of A and one row of B) is sampled at edge 0. Row i goes through i skew registers and then
hops one PE per edge, so A[i][k] meets B[k][j] in PE(i,j) at edge i + j. The MAC registers the product there and
adds it one edge later:

    PE(i,j) adds a slice  i + j + 1  edges after the slice was sampled

| 4x4 | j=0 | j=1 | j=2 | j=3 |
|-----|-----|-----|-----|-----|
| i=0 | 1 | 2 | 3 | 4 |
| i=1 | 2 | 3 | 4 | 5 |
| i=2 | 3 | 4 | 5 | 6 |
| i=3 | 4 | 5 | 6 | 7 |

So the whole result is final 2(N-1) + 2 cycles after the last slice (counting the sampling edge as 1).

## What the testbench checks (tb/tb_array.sv)
For every test: each PE writes its accumulator exactly once per real slice, never for a bubble, and every write
sits exactly i + j + 1 edges after a real slice. The expected offsets come from the model (first line of the
vector file), so the hardware is checked against the Python model, not against itself.

| Size | Accumulator writes checked (seed 1) | Off |
|------|------------------------------------|-----|
| 2x2 | 2,276 | 0 |
| 3x3 | 6,138 | 0 |
| 4x4 | 10,800 (sweep) / 20,864 (make test) | 0 |
| 5x5 | 18,375 | 0 |
| 6x6 | 25,452 | 0 |
| 7x7 | 35,574 | 0 |
| 8x8 | 58,880 | 0 |

The check was tested by breaking things on purpose:
- Model says 7 instead of 6 for PE(3,2): FAIL, every write of that PE flagged.
- PE enable driven by junk data as well as valid: FAIL, 3,980 writes off.

## What it costs: filling and draining
Cycles from the first slice until every result is final, for one N x N result with inner dimension K, slices back to back:

    cycles = (K - 1) + 2(N - 1) + 2

| Array | K | Cycles | Multiply-adds | Multipliers busy |
|-------|---|--------|---------------|------------------|
| 4x4 | 4 | 11 | 64 | 36% |
| 8x8 | 8 | 23 | 512 | 35% |

On one small multiply most of the time goes into filling and draining the array. Feeding results back to back
(memory buffers in S7-S8, tiling in S10) is what brings that number up. These are simulation cycles; no clock
speed is claimed until Vivado timing is run on the board.

## The waveform picture
`make waves` runs one small multiply (4x4, K = 4, whole numbers, one bubble) with waves on and draws
`docs/results/waves/array_4x4.svg` from the real simulation.
