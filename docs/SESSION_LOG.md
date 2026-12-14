# Session log

"Day X" in titles = number of days since Day 1 (Dec 12, 2026), counting Day 1 as 1.

| Session | Date | Day | Built | Tests | Broke / fixed | Next | Needs Amr |
|---------|------|-----|-------|-------|---------------|------|-----------|
| S1 | 2026-12-12 | 1 | Repo layout, Makefile, Q8.8 spec, Python golden model (bit-exact, cycle-level), 2-stage saturating MAC, constrained-random vector generator with 7 coverage bins, self-checking testbench | `make test` PASS: 21,435 cycles, 0 mismatches (seed 1); also PASS on seed 42; Verilator lint clean; mutation test (saturation removed) correctly FAILS | Icarus 12 has no `break` in SV loops: rewrote the read loop | S2: processing element for the systolic array + SVA checks | Review the S1 explainer; OK to create the private GitHub repo |
| S2 | 2026-12-14 | 3 | Processing element (PE): MAC + 1-cycle forwarding of A right, B down, valid, clr; Python PE model; constrained-random testbench with a forwarding invariant | `make test` PASS: tb_pe 14,319 cycles, 0 mismatches (seeds 1, 7, 42); lint clean; mutation (B forwards A) caught | Coverage counter in the generator summed raw values instead of counting hits; fixed | S3 synthesis | Read S2 explainer |
| S3 | 2026-12-14 | 3 | Yosys synthesis for Artix-7 (`make synth`), reset-style study, CI runs synthesis | MAC: 1 DSP, 35 FF, 64 LUT (was 67 FF, 96 LUT, 9 CARRY4). All tests still pass | Async resets blocked DSP register packing: product reg + adder sat in fabric. Fixed with sync reset on control/state, no reset on data | S4: 4x4 systolic array + skew logic | Read S3 explainer. At home: run Vivado synthesis on mac/pe for official utilisation + timing |
