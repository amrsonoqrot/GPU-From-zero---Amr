"""Cycle-accurate timing model of rtl/systolic_array.sv (Session 6).

The value model (fixed_point.py) says WHAT each PE computes. This model says WHEN.

Clock edges are counted from the edge that samples a slice (that edge is edge 0 for it).
For a slice sampled at edge 0:
  - row i of A goes through i skew registers, so it reaches the left edge of row i at edge i
  - it then hops one PE per edge, so A[i][k] meets B[k][j] in PE(i,j) at edge i + j
    (B takes the same path downwards: j skew registers, then i hops)
  - the MAC registers the product at that edge (stage 1) and adds it into the
    accumulator one edge later (stage 2)
So PE(i,j) writes its accumulator for that slice at edge i + j + 1.
The last PE, (N-1, N-1), writes at edge 2(N-1) + 1. Counting the sampling edge as cycle 1
(the testbench's convention), the result is complete 2(N-1) + 2 cycles after the last slice.

Usage:
  python3 array_timing.py N [K]     prints the per-PE latency table and the cost of one
                                    K-deep matrix multiply (K = inner dimension, default N)
"""
import sys


def write_edge(i, j):
    """Edges after a slice is sampled until PE(i, j) has added that slice into its accumulator."""
    return i + j + 1


def latency_table(n):
    return [[write_edge(i, j) for j in range(n)] for i in range(n)]


def done_latency(n):
    """Cycles after the last slice (sampling edge counted as 1) until every result is final."""
    return write_edge(n - 1, n - 1) + 1


def schedule(valid):
    """For a stream of slices (valid flags, one per edge, starting at edge 0), return the edges
    that sampled real slices. A slice with valid = 0 is a bubble: it moves through the array
    but no PE accumulates it."""
    return [e for e, v in enumerate(valid) if v]


def pe_writes(valid, n):
    """Every edge at which each PE writes its accumulator, for one stream of slices.
    Returns {(i, j): [edges]}. This is what the testbench measures in the hardware."""
    s = schedule(valid)
    return {(i, j): [e + write_edge(i, j) for e in s] for i in range(n) for j in range(n)}


def matmul_cost(n, k):
    """One N x N result with inner dimension K, slices fed back to back.
    Returns (cycles from the first slice until all results are final, MACs done, utilisation)."""
    cycles = (k - 1) + done_latency(n)     # K slices, the last one sampled at cycle K
    macs = n * n * k
    return cycles, macs, macs / (n * n * cycles)


def main():
    n = int(sys.argv[1]) if len(sys.argv) > 1 else 4
    k = int(sys.argv[2]) if len(sys.argv) > 2 else n
    print(f"Systolic array {n}x{n}: edges after a slice until PE(i,j) has added it")
    print("      " + " ".join(f"j={j:<3d}" for j in range(n)))
    for i, row in enumerate(latency_table(n)):
        print(f"i={i:<3d} " + " ".join(f"{v:<5d}" for v in row))
    print(f"All results final {done_latency(n)} cycles after the last slice (2(N-1)+2)")
    cycles, macs, util = matmul_cost(n, k)
    print(f"One matrix multiply, K={k}: {cycles} cycles, {macs} multiply-adds, "
          f"multipliers busy {util:.0%} of the time")


if __name__ == "__main__":
    main()
