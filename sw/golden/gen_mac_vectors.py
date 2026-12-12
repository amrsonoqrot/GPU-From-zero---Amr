"""Constrained-random stimulus + expected results for tb/tb_mac.sv.

Usage: python3 gen_mac_vectors.py OUT_FILE [SEED] [N_DOTS]
Each line: en clr a b exp_acc exp_sat   (hex, a/b 16-bit, acc 32-bit two's complement)
"""
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fixed_point import MacModel, IN_W, ACC_W  # noqa: E402

CORNERS = [0x7FFF, 0x8000, 0x0000, 0x0001, 0xFFFF, 0x0100, 0xFF00]  # max, min, 0, +eps, -eps, +1.0, -1.0


def rand_val(rng, mode):
    if mode == "corner":
        return rng.choice(CORNERS)
    if mode == "small":
        return rng.randint(-512, 511) & 0xFFFF       # |x| < 2.0
    return rng.getrandbits(IN_W)


def main():
    out = sys.argv[1]
    seed = int(sys.argv[2]) if len(sys.argv) > 2 else 1
    n_dots = int(sys.argv[3]) if len(sys.argv) > 3 else 2000
    rng = random.Random(seed)
    m = MacModel()
    rows = []
    cov = {"saturate_pos": 0, "saturate_neg": 0, "corner_inputs": 0, "idle_gaps": 0,
           "len1_dots": 0, "long_dots": 0, "sat_cleared_by_clr": 0}
    prev_sat = 0

    def emit(en, clr, a, b):
        nonlocal prev_sat
        acc, sat = m.step(en, clr, a, b)
        if sat and not prev_sat:
            cov["saturate_pos" if acc > 0 else "saturate_neg"] += 1
        if prev_sat and not sat:
            cov["sat_cleared_by_clr"] += 1
        prev_sat = sat
        rows.append(f"{en:x} {clr:x} {a & 0xFFFF:04x} {b & 0xFFFF:04x} {acc & 0xFFFFFFFF:08x} {sat:x}")

    for _ in range(n_dots):
        mode = rng.choices(["full", "small", "corner", "saturate"], [4, 3, 2, 1])[0]
        length = rng.choice([1, 2, 3, 4, 8, 16, rng.randint(1, 64)])
        cov["len1_dots"] += length == 1
        cov["long_dots"] += length >= 32
        for i in range(length):
            if mode == "saturate":
                v = rng.choice([0x7FFF, 0x8000])
                a, b = v, rng.choice([0x7FFF, 0x8000])
            else:
                a, b = rand_val(rng, mode), rand_val(rng, mode)
            cov["corner_inputs"] += (a in CORNERS) or (b in CORNERS)
            emit(1, int(i == 0), a, b)
            if rng.random() < 0.1:                     # bubble in the input stream
                cov["idle_gaps"] += 1
                emit(0, 0, rng.getrandbits(16), rng.getrandbits(16))
    for _ in range(3):
        emit(0, 0, 0, 0)

    with open(out, "w") as f:
        f.write("\n".join(rows) + "\n")
    print(f"[gen] seed={seed} dots={n_dots} cycles={len(rows)}")
    missing = [k for k, v in cov.items() if v == 0]
    for k, v in cov.items():
        print(f"[cov] {k:22s} {v}")
    if missing:
        print(f"[cov] FAIL: bins never hit: {missing}")
        sys.exit(1)
    print("[cov] all bins hit")


if __name__ == "__main__":
    main()
