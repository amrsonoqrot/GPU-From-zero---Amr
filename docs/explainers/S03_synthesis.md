# S3 explainer: synthesis, and why the reset style mattered

## What happened
Simulation says the logic is correct. Synthesis says what it costs in real hardware. Running Yosys for
the Artix-7 showed the MAC used its DSP48E1 multiplier, but the 32-bit product register and the
adder were sitting outside it in normal logic: 67 flip-flops, 96 LUTs and 9 carry chains for one MAC.

## Why
The DSP48E1 has its own registers after the multiplier (MREG) and after the adder (PREG), but they only
support a synchronous reset. Our S1 code put an asynchronous reset on every register, so synthesis
couldn't move them inside the DSP.

## The fix
- Data registers (the product, the forwarded A and B) get no reset at all: their value doesn't matter
  until a valid bit says so.
- Control and state (valid, clr, accumulator, sat flag) get a synchronous reset.

Result: the product register packs into the DSP, the add moves into the DSP's ALU, and one MAC drops
to 35 flip-flops and 64 LUTs (a third fewer LUTs, about half the flip-flops). All tests still pass.
Numbers in `docs/results/SYNTH.md`.

## Honest limits
These are Yosys estimates. Vivado's report (and the max clock frequency) still needs a Vivado run.
The saturation logic keeps the accumulator register itself in fabric; packing that too would need the
DSP's pattern detector, which isn't worth it yet.

## Interview questions
1. **Why do Xilinx DSP and BRAM blocks prefer synchronous resets?**
   Their internal pipeline registers only have synchronous reset/clock-enable inputs. Logic that needs
   an asynchronous reset can't be packed into them, so it gets built from fabric flip-flops and LUTs
   instead, costing area and speed.
2. **Is it safe to leave a register without reset?**
   Yes, if nothing observes its value before it's written: here every data register is qualified by a
   valid bit that is reset. Fewer reset nets also means less routing and fanout. Registers that hold
   state or control (FSM state, valid bits, counters) must still be reset.
3. **Synthesis passed with 1 DSP. Why isn't that the end of the story?**
   Using the DSP doesn't mean using it well: what matters is whether the pipeline registers and the
   adder are inside it. You check the utilisation report for leftover flip-flops, LUTs and carry
   chains, and the timing report for whether the path meets the clock.
