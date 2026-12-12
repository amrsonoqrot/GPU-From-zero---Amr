# S1 explainer: the MAC unit

## What it does
A MAC (multiply-accumulate) computes `acc = acc + a*b` once per clock. A matrix multiply is nothing but
dot products, and a dot product is nothing but repeated MACs. Every AI accelerator and GPU tensor unit is,
at its core, a big grid of these.

## How ours works
- Inputs are 16-bit Q8.8 fixed point: 8 integer bits, 8 fraction bits. Fixed point is just integers with an
  agreed decimal point, so the hardware is a plain integer multiplier.
- Stage 1 multiplies (`prod_q <= a*b`, 32-bit, exact). Stage 2 adds into the accumulator.
- Two stages because a DSP48E1 slice on the Artix-7 has a register after the multiplier (MREG) and one after
  the adder (PREG). Shaping the RTL like the silicon lets Vivado pack it into one DSP and run fast.
- Overflow saturates (clamps) instead of wrapping. Wrapping turns a huge positive number into a negative one,
  which in a neural network is a silent, nasty bug. Saturation is wrong-but-close and raises a flag.
- `clr` starts a new dot product without spending a cycle to zero the accumulator.

## How it's verified
- `sw/golden/fixed_point.py` models the MAC cycle by cycle, bit for bit.
- `gen_mac_vectors.py` makes ~21k cycles of constrained-random stimulus: full-range values, small values,
  corner values (max, min, 0, +/-1 LSB, +/-1.0), runs designed to saturate both ways, and random idle bubbles.
  It checks 7 coverage bins and fails if any is never hit.
- `tb_mac.sv` compares every cycle against the golden model. Result: 0 mismatches.
- A mutation test (deleting the saturation logic) makes the test fail, which shows the test can actually
  catch that bug.

## Interview questions
1. **Why fixed point instead of floating point for the first version?**
   A fixed-point multiply is an integer multiply: it maps onto one DSP slice with no normalisation or
   rounding logic, so it's smaller, faster and easier to verify. The cost is range and precision, which is
   fine for inference with well-scaled data. Floating point comes later where the range is needed.
2. **Why saturate instead of letting the accumulator wrap?**
   Two's-complement overflow flips the sign, so a large positive dot product becomes a large negative one.
   Saturation clamps to the nearest representable value, so the error is bounded and the sticky flag tells
   software the result can't be trusted.
3. **How do you detect overflow of the add in hardware?**
   Compute the sum one bit wider than the accumulator. If the top two bits differ, the result doesn't fit in
   ACC_W bits; the top bit gives the direction (positive or negative overflow).
