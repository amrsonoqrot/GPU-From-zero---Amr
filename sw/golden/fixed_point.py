"""Golden reference model for the GPU build's fixed-point arithmetic.

Bit-exact with rtl/mac.sv. RTL tests compare against this file.
"""

IN_W = 16
ACC_W = 32
FRAC = 8  # Q8.8 inputs


def wrap(x, w):
    """Interpret the low w bits of x as a signed two's-complement number."""
    x &= (1 << w) - 1
    return x - (1 << w) if x >> (w - 1) else x


def to_q88(f):
    """Float -> Q8.8 integer (round to nearest, saturate)."""
    v = int(round(f * (1 << FRAC)))
    return max(-(1 << (IN_W - 1)), min((1 << (IN_W - 1)) - 1, v))


def from_q1616(v):
    return v / float(1 << (2 * FRAC))


class MacModel:
    """Cycle-level model of rtl/mac.sv.

    step() applies one clock edge with the given inputs and returns (acc, sat)
    as the outputs read right after that edge.
    """

    ACC_MAX = (1 << (ACC_W - 1)) - 1
    ACC_MIN = -(1 << (ACC_W - 1))

    def __init__(self):
        self.prod = 0
        self.v1 = 0
        self.clr1 = 0
        self.acc = 0
        self.sat = 0

    def step(self, en, clr, a, b):
        # stage 2 uses the stage-1 registers from the previous edge
        if self.v1:
            base = 0 if self.clr1 else self.acc
            s = base + self.prod
            if s > self.ACC_MAX or s < self.ACC_MIN:
                self.acc = self.ACC_MAX if s > 0 else self.ACC_MIN
                self.sat = 1
            else:
                self.acc = s
                self.sat = 0 if self.clr1 else self.sat
        # stage 1
        if en:
            self.prod = wrap(a, IN_W) * wrap(b, IN_W)
        self.v1, self.clr1 = en, clr
        return self.acc, self.sat


def dot_q88(xs, ys):
    """Saturating dot product of two Q8.8 integer lists, result Q16.16."""
    m = MacModel()
    for i, (x, y) in enumerate(zip(xs, ys)):
        m.step(1, int(i == 0), x, y)
    acc, _ = m.step(0, 0, 0, 0)
    return acc
