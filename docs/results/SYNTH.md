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
| systolic_array 4x4 | 16 | 862 | 1,024 |
| systolic_array 8x8 | 64 | 3,934 (+96 SRL16E) | 4,096 |

## S5: how big can the array get?

| Array | DSP48E1 (of 90) | FF (of 41,600) | LUT (of 20,800) |
|-------|-----------------|----------------|-----------------|
| 4x4 | 16 (18%) | 862 (2%) | 1,024 (5%) |
| 8x8 | 64 (71%) | 3,934 (9%) | 4,096 (20%) |
| 9x9 (projected, not built) | 81 (90%) | | |

DSPs run out first: 9x9 = 81 is the largest square array that fits the 90 DSPs, before memory,
controller and UART take their share. LUTs are dominated by the saturation logic (64 per PE).
Flip-flops per PE drop below 67 in the array because the right and bottom edge PEs' unused outputs
are optimised away.

