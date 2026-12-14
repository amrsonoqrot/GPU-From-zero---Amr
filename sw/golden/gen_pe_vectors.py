"""Constrained-random stimulus + expected outputs for tb/tb_pe.sv.

Usage: python3 gen_pe_vectors.py OUT_FILE [SEED] [N_DOTS]
Each line (hex): valid clr a b | exp_valid_out exp_clr_out exp_a_out exp_b_out exp_acc exp_sat
"""
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fixed_point import MacModel  # noqa: E402

CORNERS = [0x7FFF, 0x8000, 0x0000, 0x0001, 0xFFFF, 0x0100, 0xFF00]


class PeModel:
    def __init__(self):
        self.mac = MacModel()
        self.fwd = (0, 0, 0, 0)  # valid, clr, a, b

    def step(self, valid, clr, a, b):
        acc, sat = self.mac.step(valid, clr, a, b)
        self.fwd = (valid, clr, a, b)  # forwarding regs take every cycle's input
        return self.fwd + (acc, sat)


def main():
    out = sys.argv[1]
    seed = int(sys.argv[2]) if len(sys.argv) > 2 else 1
    n_dots = int(sys.argv[3]) if len(sys.argv) > 3 else 1500
    rng = random.Random(seed)
    m = PeModel()
    rows = []
    cov = {"fwd_while_idle": 0, "back_to_back_clr": 0, "saturate": 0, "corner": 0, "long_dot": 0}
    prev_clr = 0

    def emit(valid, clr, a, b):
        nonlocal prev_clr
        r = m.step(valid, clr, a, b)
        cov["back_to_back_clr"] += int(clr and prev_clr)
        prev_clr = clr
        cov["saturate"] += r[5]
        cov["fwd_while_idle"] += int(not valid and bool(a or b))
        rows.append("%x %x %04x %04x %x %x %04x %04x %08x %x" % (
            valid, clr, a, b, r[0], r[1], r[2], r[3], r[4] & 0xFFFFFFFF, r[5]))

    for _ in range(n_dots):
        mode = rng.choices(["full", "corner", "saturate", "short"], [4, 2, 1, 2])[0]
        length = 1 if mode == "short" else rng.choice([2, 4, 8, 16, rng.randint(1, 40)])
        cov["long_dot"] += length >= 32
        for i in range(length):
            if mode == "corner":
                a, b = rng.choice(CORNERS), rng.choice(CORNERS)
                cov["corner"] += 1
            elif mode == "saturate":
                a, b = 0x7FFF, rng.choice([0x7FFF, 0x8000])
            else:
                a, b = rng.getrandbits(16), rng.getrandbits(16)
            emit(1, int(i == 0), a, b)
            if rng.random() < 0.15:
                # bubble: invalid data still gets forwarded (neighbours ignore it via valid)
                emit(0, 0, rng.getrandbits(16), rng.getrandbits(16))
    for _ in range(3):
        emit(0, 0, 0, 0)

    with open(out, "w") as f:
        f.write("\n".join(rows) + "\n")
    print(f"[gen] seed={seed} dots={n_dots} cycles={len(rows)}")
    for k, v in cov.items():
        print(f"[cov] {k:18s} {v}")
    missing = [k for k, v in cov.items() if v == 0]
    if missing:
        print(f"[cov] FAIL: bins never hit: {missing}")
        sys.exit(1)
    print("[cov] all bins hit")


if __name__ == "__main__":
    main()
