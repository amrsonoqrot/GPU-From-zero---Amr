"""Matrix-multiply tests for tb/tb_array.sv (systolic array of size N).

Usage: python3 gen_array_vectors.py OUT_FILE N [SEED] [N_TESTS]
Lines:
  T o_00 .. o_{N-1,N-1}                 first line: edges after a slice until PE(i,j) adds it
                                        (from array_timing.py, the cycle-accurate model)
  S v c a_0 .. a_{N-1} b_0 .. b_{N-1}   one input slice per cycle (hex)
  C c_00 .. c_{N-1,N-1} s_00 .. s_{N-1,N-1}   expected results (wait, then check)
"""
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fixed_point import MacModel  # noqa: E402
from array_timing import latency_table  # noqa: E402

CORNERS = [0x7FFF, 0x8000, 0x0000, 0x0001, 0xFFFF, 0x0100, 0xFF00]


def matmul_expected(A, B, n, k):
    """Per-element result of the saturating MAC, accumulating in k order."""
    C, S = [[0] * n for _ in range(n)], [[0] * n for _ in range(n)]
    for i in range(n):
        for j in range(n):
            m = MacModel()
            for kk in range(k):
                m.step(1, int(kk == 0), A[i][kk], B[kk][j])
            C[i][j], S[i][j] = m.step(0, 0, 0, 0)
    return C, S


def gen_val(rng, mode):
    if mode == "corner":
        return rng.choice(CORNERS)
    if mode == "small":
        return rng.randint(-512, 511) & 0xFFFF
    if mode == "saturate":
        return rng.choice([0x7FFF, 0x8000, 0x7F00])
    return rng.getrandbits(16)


def main():
    out, n = sys.argv[1], int(sys.argv[2])
    seed = int(sys.argv[3]) if len(sys.argv) > 3 else 1
    n_tests = int(sys.argv[4]) if len(sys.argv) > 4 else 200
    rng = random.Random(seed * 1000 + n)
    lines = ["T " + " ".join(str(v) for row in latency_table(n) for v in row)]
    cov = {m: 0 for m in ["full", "small", "corner", "saturate", "identity", "zero"]}
    cov.update({"k_eq_1": 0, "k_gt_2n": 0, "bubbles": 0, "any_sat": 0, "no_bubble_test": 0})

    def to_s(x):
        return x & 0xFFFF

    for _ in range(n_tests):
        mode = rng.choices(list(cov)[:6], [5, 4, 2, 2, 1, 1])[0]
        cov[mode] += 1
        k = rng.choice([1, 2, n, 2 * n, rng.randint(1, 40)])
        cov["k_eq_1"] += k == 1
        cov["k_gt_2n"] += k > 2 * n
        if mode == "identity":          # A = I (1.0 on the diagonal, Q8.8) -> C = B as Q16.16
            k = n
            A = [[0x0100 if i == kk else 0 for kk in range(k)] for i in range(n)]
            B = [[gen_val(rng, "full") for _ in range(n)] for _ in range(k)]
        elif mode == "zero":
            A = [[0] * k for _ in range(n)]
            B = [[gen_val(rng, "full") for _ in range(n)] for _ in range(k)]
        else:
            A = [[gen_val(rng, mode) for _ in range(k)] for _ in range(n)]
            B = [[gen_val(rng, mode) for _ in range(n)] for _ in range(k)]
        C, S = matmul_expected(A, B, n, k)
        cov["any_sat"] += any(any(r) for r in S)
        bubble_p = rng.choice([0.0, 0.0, 0.2, 0.5])
        cov["no_bubble_test"] += bubble_p == 0.0
        for kk in range(k):
            while rng.random() < bubble_p:   # junk data, valid=0
                cov["bubbles"] += 1
                junk = " ".join("%04x" % rng.getrandbits(16) for _ in range(2 * n))
                lines.append(f"S 0 0 {junk}")
            a = " ".join("%04x" % to_s(A[i][kk]) for i in range(n))
            b = " ".join("%04x" % to_s(B[kk][j]) for j in range(n))
            lines.append(f"S 1 {int(kk == 0)} {a} {b}")
        cs = " ".join("%08x" % (C[i][j] & 0xFFFFFFFF) for i in range(n) for j in range(n))
        ss = " ".join(str(S[i][j]) for i in range(n) for j in range(n))
        lines.append(f"C {cs} {ss}")

    with open(out, "w") as f:
        f.write("\n".join(lines) + "\nE\n")
    print(f"[gen] N={n} seed={seed} tests={n_tests} lines={len(lines)}")
    for kk, v in cov.items():
        print(f"[cov] {kk:15s} {v}")
    missing = [kk for kk, v in cov.items() if v == 0]
    if missing:
        print(f"[cov] FAIL: bins never hit: {missing}")
        sys.exit(1)
    print("[cov] all bins hit")


if __name__ == "__main__":
    main()
