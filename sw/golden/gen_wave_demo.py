"""One small, readable matrix multiply for the waveform pictures (make waves).

Usage: python3 gen_wave_demo.py OUT_FILE
A 4x4 array, K = 4, small whole numbers so the values can be read in the waves,
and one bubble (valid = 0) between slice 1 and slice 2 to show that nothing moves out of step.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from array_timing import latency_table  # noqa: E402
from gen_array_vectors import matmul_expected  # noqa: E402

N, K = 4, 4
ONE = 0x0100                                    # 1.0 in Q8.8
A = [[(i + k + 1) * ONE for k in range(K)] for i in range(N)]       # A[i][k] = i + k + 1
B = [[ONE if k == j else (ONE if k == (j + 1) % K else 0) for j in range(N)] for k in range(K)]  # 1 on the diagonal and below it


def main():
    lines = ["T " + " ".join(str(v) for row in latency_table(N) for v in row)]
    for k in range(K):
        if k == 2:
            lines.append("S 0 0 " + " ".join(["dead"] * (2 * N)))    # a bubble: junk, valid = 0
        a = " ".join("%04x" % A[i][k] for i in range(N))
        b = " ".join("%04x" % B[k][j] for j in range(N))
        lines.append(f"S 1 {int(k == 0)} {a} {b}")
    C, S = matmul_expected(A, B, N, K)
    lines.append("C " + " ".join("%08x" % (C[i][j] & 0xFFFFFFFF) for i in range(N) for j in range(N))
                 + " " + " ".join(str(S[i][j]) for i in range(N) for j in range(N)))
    with open(sys.argv[1], "w") as f:
        f.write("\n".join(lines) + "\nE\n")
    print("[wave demo] C =", [[C[i][j] / 65536 for j in range(N)] for i in range(N)])


if __name__ == "__main__":
    main()
