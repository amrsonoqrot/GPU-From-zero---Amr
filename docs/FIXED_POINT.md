# Number format

| Signal | Format | Bits | Range | Resolution |
|--------|--------|------|-------|------------|
| Inputs a, b | Q8.8 signed | 16 | -128.0 .. +127.996 | 1/256 |
| Product | Q16.16 signed | 32 | exact, never overflows | 1/65536 |
| Accumulator | Q16.16 signed, saturating | 32 | -32768.0 .. +32767.99998 | 1/65536 |

Why Q8.8 first: 16x16 multiplies fit one DSP48E1 (25x18 multiplier), so the Basys 3's 90 DSPs give up to 90
multipliers. Floating point (FP16/bfloat16) comes later in Phase B.

Saturation: when a sum leaves the 32-bit range the accumulator clamps to the max or min value and raises a
sticky `sat` flag, instead of wrapping around to a value with the wrong sign. `clr` starts a new dot product
and clears `sat`.

Golden model: `sw/golden/fixed_point.py` (bit-exact, cycle-level).
