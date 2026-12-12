# Session log

"Day X" in titles = number of days since Day 1 (Dec 12, 2026), counting Day 1 as 1.

| Session | Date | Day | Built | Tests | Broke / fixed | Next | Needs Amr |
|---------|------|-----|-------|-------|---------------|------|-----------|
| S1 | 2026-12-12 | 1 | Repo layout, Makefile, Q8.8 spec, Python golden model (bit-exact, cycle-level), 2-stage saturating MAC, constrained-random vector generator with 7 coverage bins, self-checking testbench | `make test` PASS: 21,435 cycles, 0 mismatches (seed 1); also PASS on seed 42; Verilator lint clean; mutation test (saturation removed) correctly FAILS | Icarus 12 has no `break` in SV loops: rewrote the read loop | S2: processing element for the systolic array + SVA checks | Review the S1 explainer; OK to create the private GitHub repo |
