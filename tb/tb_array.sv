// tb_array.sv - self-checking testbench for rtl/systolic_array.sv
// Streams matrices from sw/golden/gen_array_vectors.py, then checks every C[i][j]
// and sat flag against the Python golden model, and checks the latency is exactly
// 2*(N-1)+2 cycles after the last slice (and that results then stay put).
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

    r = $fscanf(fd, "%s", tok);
    while (r == 1 && tok != "E") begin
      if (tok == "S") begin
        r = $fscanf(fd, "%h", v32); valid = v32[0];
        r = $fscanf(fd, "%h", v32); clr   = v32[0];
        for (i = 0; i < N; i++) begin r = $fscanf(fd, "%h", v32); a_vec[i*IN_W +: IN_W] = v32[15:0]; end
        for (i = 0; i < N; i++) begin r = $fscanf(fd, "%h", v32); b_vec[i*IN_W +: IN_W] = v32[15:0]; end
        @(posedge clk); slices++;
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
        @(negedge clk);
      end
      r = $fscanf(fd, "%s", tok);
    end
    $fclose(fd);
    $display("[tb_array] N=%0d tests=%0d slices=%0d errors=%0d latency=%0d cycles (worst seen %0d)", N, tests, slices, errors, EXP_LAT, max_lat);
    assert (max_lat == EXP_LAT) else begin $error("no test needed the full latency: is EXP_LAT too big?"); errors++; end
    if (errors == 0 && tests > 50) $display("PASS tb_array N=%0d", N);
    else                           $display("FAIL tb_array N=%0d", N);
    $finish;
  end
endmodule
