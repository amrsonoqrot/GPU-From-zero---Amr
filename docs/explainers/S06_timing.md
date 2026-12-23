# S6 explainer: when does each answer arrive?

## What we did
- Wrote a cycle-accurate timing model of the array in Python (`sw/golden/array_timing.py`). The value model
  says WHAT each PE computes; this one says WHEN.
- Made the array testbench watch every PE's accumulator. Each PE must write exactly once per real slice,
  never for a bubble, and exactly i + j + 1 edges after the slice was sampled. The expected numbers come from
  the Python model, so hardware and model are checked against each other.
- Broke it on purpose twice (a wrong number in the model, and a PE that also adds bubbles): both fail.
- `make waves` draws a waveform picture of one small multiply straight from the simulation.

## The idea in one picture
Think of a stadium wave. Row 0 stands up first, row 1 one beat later, and so on. In the array, row i of A
starts i cycles late (the skew) and every hop to the right costs one more cycle. So PE(i,j) gets its numbers
i + j cycles after they were sent in, and adds them one cycle after that.

| 4x4 | j=0 | j=1 | j=2 | j=3 |
|-----|-----|-----|-----|-----|
| i=0 | 1 | 2 | 3 | 4 |
| i=1 | 2 | 3 | 4 | 5 |
| i=2 | 3 | 4 | 5 | 6 |
| i=3 | 4 | 5 | 6 | 7 |

The corner PE (3,3) is last, which is where the 2(N-1) + 2 cycles of latency come from.

## What we learned
One 4x4 multiply with K = 4 takes 11 cycles but only 4 of them are "full" work for every multiplier:
the multipliers are busy 36% of the time. The rest is filling the array at the start and draining it at
the end. That is why real accelerators stream work back to back, and why the next sessions build memory
buffers (S7-S8) and tiling (S10).

## Interview questions
1. **What is the latency of an N x N output-stationary systolic array, and where does it come from?**
   2(N-1) + 2 cycles after the last input: N-1 cycles of skew, N-1 hops across the array, and the 2-stage
   MAC (multiply register, then accumulate). The bottom-right PE is the last one to finish.
2. **Why check timing against a model instead of only checking the final answer?** A design can give the
   right numbers with the wrong timing (an extra register, a bubble that gets added as a zero). The controller
   and the memory we build next depend on knowing the exact cycle a result is ready, so the timing is part of
   the spec, and a model makes it testable.
3. **What is utilisation and how do you raise it?** Useful multiply-adds divided by (multipliers x cycles).
   For one small job it is low because of fill and drain (36% here). You raise it by keeping the array fed:
   stream the next job in while the last one drains, use bigger K, and tile big matrices.
