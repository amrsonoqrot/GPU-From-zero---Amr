// tb_array.sv - self-checking testbench for rtl/systolic_array.sv
// Streams matrices from sw/golden/gen_array_vectors.py, then checks every C[i][j]
// and sat flag against the Python golden model, and checks the latency is exactly
// 2*(N-1)+2 cycles after the last slice (and that results then stay put).
// S6: it also watches every PE's accumulator write and checks the whole write schedule
// against the cycle-accurate model (sw/golden/array_timing.py, the T line of the vector file):
// each PE writes exactly once per real slice, exactly T(i,j) edges after that slice was
// sampled, and never for a bubble.
`timescale 1ns/1ps
module tb_array;
  parameter int N = 4;
  localparam int IN_W = 16, ACC_W = 32;
  localparam int EXP_LAT = 2*(N-1) + 2;

  logic clk = 0, rst_n = 0, valid = 0, clr = 0;
  logic [N*IN_W-1:0]    a_vec = '0, b_vec = '0;
  logic [N*N*ACC_W-1:0] c_flat;
  logic [N*N-1:0]       sat_flat;

  systolic_array #(.N(N), .IN_W(IN_W), .ACC_W(ACC_W)) dut (.*);
  always #5 clk = ~clk;

  always @(posedge clk) if (rst_n) begin
    #1 assert (!$isunknown(c_flat) && !$isunknown(sat_flat)) else $error("X on outputs at %0t", $time);
  end

  integer fd, r, i, tests = 0, errors = 0, lat_errors = 0, slices = 0;
  reg [8*4-1:0] tok;
  logic [31:0] v32;
  logic [ACC_W-1:0] exp_c [N*N];
  logic             exp_s [N*N];
  logic             ok;
  integer           lat, max_lat = 0;
  string vec_file;

  // ---- S6: timing monitors ----
  int cyc = 0;                       // edge counter: an edge reads the value before it counts up
  always @(posedge clk) cyc <= cyc + 1;
  int  t_model [N*N];                // from the T line
  int  n_wr [N*N], first_wr [N*N], last_wr [N*N];
  localparam int RING = 1024;        // looks back at most 2N-1 edges, so a ring is enough
  int  real_at [RING];               // real_at[e % RING] == e: edge e sampled a real slice
  int  t_first = -1, t_last = -1, k_real = 0, timing_errors = 0, writes_checked = 0;
  for (genvar gi = 0; gi < N; gi++) begin : g_mon_i
    for (genvar gj = 0; gj < N; gj++) begin : g_mon_j
      localparam int E = gi*N + gj;
      // v1 high before an edge = the accumulator of PE(gi,gj) is written at that edge
      always @(posedge clk) if (rst_n && dut.g_row[gi].g_col[gj].u_pe.u_mac.v1) begin
        if (n_wr[E] == 0) first_wr[E] = cyc;
        n_wr[E]++; last_wr[E] = cyc; writes_checked++;
        if (real_at[(cyc - t_model[E]) % RING] != cyc - t_model[E]) begin
          timing_errors++;
          if (timing_errors <= 5) $display("TIMING: PE(%0d,%0d) wrote at edge %0d, no real slice %0d edges before", gi, gj, cyc, t_model[E]);
        end
      end
    end
  end

  task automatic compare(output logic match);
    match = 1;
    for (int e = 0; e < N*N; e++)
      if (c_flat[e*ACC_W +: ACC_W] !== exp_c[e] || sat_flat[e] !== exp_s[e]) match = 0;
  endtask

  initial begin
    if (!$value$plusargs("VEC=%s", vec_file)) vec_file = "sim/array_vectors.txt";
    fd = $fopen(vec_file, "r");
    if (fd == 0) begin $display("FAIL: cannot open %s", vec_file); $finish; end
    if ($test$plusargs("WAVES")) begin $dumpfile("sim/tb_array.vcd"); $dumpvars(0, tb_array); end
    repeat (3) @(posedge clk);
    @(negedge clk) rst_n = 1;

    for (int e = 0; e < N*N; e++) begin n_wr[e] = 0; t_model[e] = 0; end
    for (int e = 0; e < RING; e++) real_at[e] = -1;
    r = $fscanf(fd, "%s", tok);
    while (r == 1 && tok != "E") begin
      if (tok == "T") begin
        for (i = 0; i < N*N; i++) r = $fscanf(fd, "%d", t_model[i]);
      end else if (tok == "S") begin
        r = $fscanf(fd, "%h", v32); valid = v32[0];
        r = $fscanf(fd, "%h", v32); clr   = v32[0];
        for (i = 0; i < N; i++) begin r = $fscanf(fd, "%h", v32); a_vec[i*IN_W +: IN_W] = v32[15:0]; end
        for (i = 0; i < N; i++) begin r = $fscanf(fd, "%h", v32); b_vec[i*IN_W +: IN_W] = v32[15:0]; end
        @(posedge clk); slices++;
        if (valid) begin real_at[cyc % RING] = cyc; if (t_first < 0) t_first = cyc; t_last = cyc; k_real++; end
        @(negedge clk);
      end else if (tok == "C") begin
        for (i = 0; i < N*N; i++) begin r = $fscanf(fd, "%h", v32); exp_c[i] = v32; end
        for (i = 0; i < N*N; i++) begin r = $fscanf(fd, "%h", v32); exp_s[i] = v32[0]; end
        valid = 0; clr = 0; a_vec = '0; b_vec = '0;
        // The last slice was sampled one edge ago (lat = 1). The bottom-right PE gets its
        // last product EXP_LAT edges after that slice, so the full result must be there
        // exactly then. Measure when it first appears (for the report), then require it
        // at EXP_LAT and after.
        lat = 1;
        compare(ok);
        while (!ok && lat < EXP_LAT) begin
          @(posedge clk); #1; lat++;
          compare(ok);
        end
        if (lat > max_lat) max_lat = lat;
        while (lat < EXP_LAT) begin @(posedge clk); #1; lat++; end
        compare(ok);
        tests++;
        if (!ok) begin
          errors++;
          if (errors <= 5) begin
            $display("MISMATCH test %0d:", tests);
            for (int e = 0; e < N*N; e++)
              if (c_flat[e*ACC_W +: ACC_W] !== exp_c[e] || sat_flat[e] !== exp_s[e])
                $display("  C[%0d][%0d] = %h sat=%0d  expected %h sat=%0d", e/N, e%N,
                         c_flat[e*ACC_W +: ACC_W], sat_flat[e], exp_c[e], exp_s[e]);
          end
        end else begin
          // results must hold steady afterwards
          repeat (3) begin @(posedge clk); #1; compare(ok); if (!ok) begin errors++; $display("results changed after done, test %0d", tests); end end
        end
        // S6: every PE wrote once per real slice; its first and last write sit exactly
        // t_model edges after the first and last real slice
        for (int e = 0; e < N*N; e++) begin
          if (n_wr[e] != k_real || first_wr[e] - t_first != t_model[e] || last_wr[e] - t_last != t_model[e]) begin
            timing_errors++;
            if (timing_errors <= 5) $display("TIMING test %0d PE(%0d,%0d): %0d writes for %0d slices, first +%0d, last +%0d, model +%0d",
                                             tests, e/N, e%N, n_wr[e], k_real, first_wr[e] - t_first, last_wr[e] - t_last, t_model[e]);
          end
          n_wr[e] = 0;
        end
        t_first = -1; k_real = 0;
        @(negedge clk);
      end
      r = $fscanf(fd, "%s", tok);
    end
    $fclose(fd);
    $display("[tb_array] N=%0d tests=%0d slices=%0d errors=%0d latency=%0d cycles (worst seen %0d)", N, tests, slices, errors, EXP_LAT, max_lat);
    $display("[tb_array] timing: %0d accumulator writes checked against the model, %0d off", writes_checked, timing_errors);
    if (t_model[N*N-1] + 1 != EXP_LAT) begin $error("model and testbench disagree on the latency"); errors++; end
    errors += timing_errors;
    assert (max_lat == EXP_LAT) else begin $error("no test needed the full latency: is EXP_LAT too big?"); errors++; end
    if (errors == 0 && tests >= ($test$plusargs("DEMO") ? 1 : 51)) $display("PASS tb_array N=%0d", N);
    else                           $display("FAIL tb_array N=%0d", N);
    $finish;
  end
endmodule
