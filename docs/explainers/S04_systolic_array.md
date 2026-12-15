# S4 explainer: the 4x4 systolic array + skew

## What it does
16 PEs in a 4x4 grid multiply two matrices. Each cycle the caller hands in one "k slice": column k of A
(one number per row) and row k of B (one number per column). After the last slice, PE(i,j) holds
C[i][j] = sum over k of A[i][k] * B[k][j].

## Why it needs skew
A[i][k] enters row i at the left and needs j hops to reach column j.
B[k][j] enters column j at the top and needs i hops to reach row i. If both entered at the same time,
A would reach PE(i,j) after j cycles and B after i cycles: they only meet on the diagonal.
The skew stage delays row i of A by i cycles and column j of B by j cycles. Now both arrive at
PE(i,j) after i + j cycles. They meet everywhere. valid and clr ride along with A, skewed the same way.

## Latency
The last slice reaches the bottom-right PE after (N-1) skew + (N-1) hops, then the MAC needs 2 more
cycles: 2(N-1) + 2 = 8 cycles for N = 4. The testbench checks this exact number.

## How it's verified
200 random matrix multiplies (K from 1 to 40): random, small, corner values, saturation, identity
(C must equal B) and zero matrices, with and without random bubbles in the input stream. Every C[i][j]
and sat flag is compared with the Python model; 0 mismatches. Results must be there exactly 8 cycles after
the last slice and stay put. Removing the skew on B makes 190 of 200 tests fail.

## Interview questions
1. **Why does a systolic array need input skew?** A travels right and B travels down, so without delays they
   only meet on the diagonal. Delaying row i and column j by i and j cycles makes every pair arrive at its PE
   on the same cycle.
2. **What's the latency of an NxN output-stationary array for one matrix with K slices?** K cycles to feed it,
   then 2(N-1) cycles of skew + propagation, plus the MAC pipeline (2 here): K + 2N cycles total.
3. **How would you test a systolic array beyond random data?** Structured cases with known answers
   (identity gives C = B, zero gives C = 0), corner values and overflow, bubbles in the input stream,
   an exact latency check, and a mutation test that removes the skew to prove the test catches it.
