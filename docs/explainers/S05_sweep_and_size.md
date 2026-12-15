# S5 explainer: does it work at every size, and how big can it get?

## What we did
- Ran the full array test at every size from 2x2 to 8x8 (`make sweep`). All pass, and the latency is
  exactly 2(N-1)+2 cycles at every size. A design that only works at the size you tested is a bug waiting.
- Functional coverage: the test generator counts 11 situations (random, small, corner, saturation,
  identity, zero matrices, K = 1, K > 2N, bubbles, at least one saturation, tests with no bubbles) and fails
  if any is never hit.
- Synthesised 4x4 and 8x8 with Yosys to see what grows.

## What we learned
| Array | DSP (of 90) | FF | LUT |
|-------|-------------|----|-----|
| 4x4 | 16 | 862 | 1,024 |
| 8x8 | 64 | 3,934 | 4,096 |
DSPs are the limit: 9x9 = 81 is the biggest square that fits, and memory, control and UART still need room.
So the size is a trade-off, not "as big as possible". Estimates from Yosys; Vivado numbers come later.

## Interview questions
1. **Why test a parameterised design at many sizes?** Edge cases hide at small sizes (N = 2 has only one
   skew stage) and large ones (long delay lines). Index bugs often only show at some N.
2. **What limits the array size on this FPGA?** The 90 DSP slices: one per PE, so 9x9 max; in practice less
   because other blocks need resources. After that, LUTs (the saturation logic uses 64 per PE).
3. **What is functional coverage and why isn't "lots of random tests" enough?** Coverage is a list of
   situations the tests must actually hit. Random tests can miss rare cases (like K = 1 or overflow), so you
   measure which ones happened and fail the run if a planned case never did.
