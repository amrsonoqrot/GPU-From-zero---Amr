# Synthesis results (Yosys 0.33, `synth_xilinx -family xc7`)

Reproduce with `make synth`. These are Yosys estimates for the Artix-7. Vivado numbers (utilisation and
max clock) come later from a Vivado run on the board's toolchain; until then no clock speed is claimed.

## S3: reset style vs DSP packing (one MAC unit)

| Version | DSP48E1 | Flip-flops | LUTs | CARRY4 | Note |
|---------|---------|-----------|------|--------|------|
| S1 original: async reset on every register | 1 | 67 (FDCE) | 96 | 9 | product reg and adder stayed in fabric |
| Product register without reset | 1 | 35 (FDCE) | 64 | 0 | product reg packed into the DSP (MREG), add moved into the DSP |
| **Final: sync reset on control/state, no reset on data** | **1** | **35 (FDRE)** | **64** | **0** | also removes the reset inverters (67 INV → 3) |

Same tests pass on every version (`make test`, seeds 1 and 42).

## Per block (final RTL)

| Block | DSP48E1 | FF | LUT |
|-------|---------|----|-----|
| mac | 1 | 35 | 64 |
| pe  | 1 | 67 | 64 |

Board budget (XC7A35T): 90 DSP48E1, 41,600 FF, 20,800 LUT. A 4x4 array of PEs is about 16 DSPs and
~1k LUTs by these numbers, so there is room for a bigger array later; DSPs run out first (90 max).
