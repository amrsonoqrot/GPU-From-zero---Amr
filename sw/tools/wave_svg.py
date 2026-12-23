"""Draws chosen signals of a VCD file as a clean waveform picture (SVG), for the docs and the videos.

Usage: python3 sw/tools/wave_svg.py sim/tb_array.vcd docs/results/waves/array_4x4.svg
The signals, their labels and how values are shown are listed in PLOT below.
Only the standard library is used.
"""
import sys

N = 4


def parse(path):
    """Returns {full.name: [(time, value_string), ...]} and the clock period."""
    ids, scope, data = {}, [], {}
    with open(path) as f:
        tokens = f.read().split()
    i, t = 0, 0
    while i < len(tokens):
        tok = tokens[i]
        if tok == "$scope":
            scope.append(tokens[i + 2]); i += 4; continue
        if tok == "$upscope":
            scope.pop(); i += 2; continue
        if tok == "$var":                       # $var type width id name [range] $end
            j = tokens.index("$end", i)
            ident, name = tokens[i + 3], tokens[i + 4]
            ids.setdefault(ident, []).append(".".join(scope + [name])); i = j + 1; continue
        if tok.startswith("$"):
            j = tokens.index("$end", i) if tok not in ("$dumpvars", "$end") else i
            i = (j + 1) if tok not in ("$dumpvars", "$end") else i + 1; continue
        if tok.startswith("#"):
            t = int(tok[1:]); i += 1; continue
        if tok[0] in "bBrR":
            val, ident = tok[1:], tokens[i + 1]; i += 2
        else:
            val, ident = tok[0], tok[1:]; i += 1
        for name in ids.get(ident, []):
            data.setdefault(name, []).append((t, val))
    return data


def value_at(series, t):
    v = None
    for ts, val in series:
        if ts > t:
            break
        v = val
    return v


def as_int(v, signed_bits=None):
    if v is None or any(c in v for c in "xXzZ"):
        return None
    n = int(v, 2)
    if signed_bits and n >= 1 << (signed_bits - 1):
        n -= 1 << signed_bits
    return n


PE = "tb_array.dut.g_row[{i}].g_col[{j}].u_pe"
# (label, signal, kind, how to show a value)
PLOT = [("clock", "tb_array.clk", "clk", None),
        ("valid (slice is real)", "tb_array.valid", "bit", None),
        ("clr (new result)", "tb_array.clr", "bit", None)]
for r in range(N):
    PLOT.append((f"A into row {r}", "tb_array.dut.a_sk", "bus",
                 lambda v, r=r: (lambda n: None if n is None else ("junk" if (n >> (16 * r)) & 0xFFFF == 0xDEAD else f"{((n >> (16 * r)) & 0xFFFF) / 256:g}"))(as_int(v))))
for d in range(N):
    PLOT.append((f"PE({d},{d}) adds", PE.format(i=d, j=d) + ".u_mac.v1", "bit", None))
for (i, j) in [(0, 0), (3, 3)]:
    PLOT.append((f"C[{i}][{j}]", PE.format(i=i, j=j) + ".acc", "bus",
                 lambda v: (lambda n: None if n is None else f"{n / 65536:g}")(as_int(v, 32))))

BG, GRID, TEXT, DIM, GOLD, LINE, HI = "#0c0e11", "#20252c", "#e4e0d4", "#7c848e", "#ecb862", "#9cc8f2", "#86e08f"


def draw(data, out):
    clk = data["tb_array.clk"]
    rises = [t for (t, v), (_, p) in zip(clk[1:], clk[:-1]) if v == "1" and p == "0"]
    period = rises[1] - rises[0]
    valid = data["tb_array.valid"]
    first = next(t for t, v in valid if v == "1")
    t0 = first - period // 2
    t1 = t0 + 17 * period
    lw, cw, rh, top = 220, 56, 40, 50
    ncyc = (t1 - t0) // period
    W, H = lw + ncyc * cw + 30, top + len(PLOT) * rh + 50
    x = lambda t: lw + (t - t0) / period * cw
    s = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}" font-family="JetBrains Mono, Menlo, monospace">',
         f'<rect width="{W}" height="{H}" fill="{BG}"/>',
         f'<text x="20" y="30" fill="{GOLD}" font-size="16" font-weight="700">4x4 systolic array: one matrix multiply, K = 4, one bubble</text>']
    for c in range(ncyc + 1):
        tx = t0 + period // 2 + c * period
        if tx > t1:
            break
        s.append(f'<line x1="{x(tx):.1f}" y1="{top - 8}" x2="{x(tx):.1f}" y2="{H - 40}" stroke="{GRID}" stroke-width="1"/>')
    for k, (label, sig, kind, fmt) in enumerate(PLOT):
        y0 = top + k * rh + 8
        y1 = y0 + rh - 16
        s.append(f'<text x="20" y="{(y0 + y1) / 2 + 5:.1f}" fill="{TEXT if kind != "clk" else DIM}" font-size="13">{label}</text>')
        series = data[sig]
        pts = [(t0, value_at(series, t0))] + [(t, v) for t, v in series if t0 < t < t1]
        if kind in ("clk", "bit"):
            col = DIM if kind == "clk" else (HI if "adds" in label else LINE)
            path, prev = [], None
            for n_, (t, v) in enumerate(pts):
                yy = y1 if v != "1" else y0
                if prev is None:
                    path.append(f"M{x(t):.1f},{yy}")
                else:
                    path.append(f"L{x(t):.1f},{prev}L{x(t):.1f},{yy}")
                prev = yy
            path.append(f"L{x(t1):.1f},{prev}")
            s.append(f'<path d="{"".join(path)}" fill="none" stroke="{col}" stroke-width="2"/>')
        else:
            shown = []
            for t, v in pts:
                lab = fmt(v)
                if shown and shown[-1][1] == lab:
                    continue
                shown.append((t, lab))
            for n_, (t, lab) in enumerate(shown):
                te = shown[n_ + 1][0] if n_ + 1 < len(shown) else t1
                xa, xb, ym = x(t), x(te), (y0 + y1) / 2
                col = GOLD if label.startswith("C[") else LINE
                s.append(f'<path d="M{xa + 4:.1f},{y0}L{xb - 4:.1f},{y0}L{xb:.1f},{ym}L{xb - 4:.1f},{y1}L{xa + 4:.1f},{y1}L{xa:.1f},{ym}Z" fill="none" stroke="{col}" stroke-width="1.6"/>')
                if lab is not None and xb - xa > 22:
                    s.append(f'<text x="{(xa + xb) / 2:.1f}" y="{ym + 4.5:.1f}" fill="{TEXT}" font-size="12" text-anchor="middle">{lab}</text>')
    s.append(f'<text x="20" y="{H - 15}" fill="{DIM}" font-size="12">Real simulation (Icarus Verilog), values as numbers. Row r starts r cycles late (the skew), so each PE adds one cycle after its neighbour.</text>')
    s.append("</svg>")
    with open(out, "w") as f:
        f.write("\n".join(s))
    print(f"[waves] {out}: {len(PLOT)} signals, {ncyc} cycles")


if __name__ == "__main__":
    draw(parse(sys.argv[1]), sys.argv[2])
