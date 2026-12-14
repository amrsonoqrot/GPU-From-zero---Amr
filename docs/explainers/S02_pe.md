# S2 explainer: the processing element (PE)

## What it does
A systolic array is a grid of identical cells. Each cell (PE) owns one number of the output matrix C.
Every clock, A values flow one step right and B values flow one step down. When A[i][k] meets B[k][j]
inside PE(i,j), the PE multiplies them and adds the result to its running total. After all k have
passed through, PE(i,j) holds C[i][j].

Our PE = the S1 MAC + four forwarding registers (A right, B down, valid, clr).

## Why it's built that way
- **Only neighbour wires.** No PE talks to memory or to far-away PEs. Short wires are fast, and the
  same small cell tiles into any size grid. This is the core idea behind tensor-unit style hardware.
- **Data reuse.** Each A value is read from memory once but used by every PE in its row. Each B value is
  used by every PE in its column. Memory traffic, not math, is usually the bottleneck, and this cuts it.
- **Output-stationary.** The result stays put and the inputs move. Fewer moving parts than also moving
  partial sums, and the accumulator lives right next to the multiplier (inside the DSP).
- **valid/clr ride along with A.** Bubbles in the stream don't corrupt results: a PE only accumulates
  when valid is high, and clr starts a new dot product with no wasted cycle.

## How it's verified
Python model of the PE (forwarding + MAC), 14,319 cycles of constrained-random stimulus with bubbles,
corner values and saturation; 0 mismatches on two seeds. A separate assertion checks that every output
is exactly the previous cycle's input. A broken PE (B port forwarding A) is caught.

## Interview questions
1. **Why does a systolic array need fewer memory reads than N² independent MAC units?**
   Each value is fetched once and passed between neighbours, so an A element is reused across a whole
   row and a B element down a whole column. N² independent MACs would each fetch both operands, so
   memory bandwidth grows N times faster than in the array.
2. **What's the latency cost of the forwarding registers?**
   Data reaches the far corner PE(N-1,N-1) after about 2(N-1) extra cycles, so an NxN multiply with K
   terms takes roughly K + 2N cycles plus the MAC pipeline. For big K that overhead is small, which is
   why these arrays like large matrices.
3. **Output-stationary vs weight-stationary: what's the difference?**
   Output-stationary keeps C in place and streams A and B. Weight-stationary preloads B (weights) into
   the PEs and streams A in while partial sums flow out. Weight-stationary wins when the same weights
   are reused for many inputs (neural-net inference); output-stationary is simpler and good for general
   matrix multiply.
