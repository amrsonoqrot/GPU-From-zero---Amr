// tb_mac.sv - self-checking testbench for rtl/mac.sv
// Drives vectors from sw/golden/gen_mac_vectors.py and checks every cycle
// against the Python golden model's expected acc/sat.
`timescale 1ns/1ps
module tb_mac;
  logic clk = 0, rst_n = 0, en = 0, clr = 0;
  logic signed [15:0] a = 0, b = 0;
  logic signed [31:0] acc;
  logic sat;

  mac #(.IN_W(16), .ACC_W(32)) dut (.*);

  always #5 clk = ~clk;   // 100 MHz, the Basys 3 oscillator

  // Immediate assertions on invariants that must hold every cycle.
  always @(posedge clk) if (rst_n) begin
    assert (!$isunknown(acc) && !$isunknown(sat))
      else $error("X/Z on outputs at %0t", $time);
  end

  integer fd, r, cycles = 0, errors = 0, sat_cycles = 0;
  logic [3:0]  f_en, f_clr, f_sat;
  logic [15:0] f_a, f_b;
  logic [31:0] f_acc;
  string vec_file;

  initial begin
    if (!$value$plusargs("VEC=%s", vec_file)) vec_file = "sim/mac_vectors.txt";
    fd = $fopen(vec_file, "r");
    if (fd == 0) begin $display("FAIL: cannot open %s", vec_file); $finish; end
    if ($test$plusargs("WAVES")) begin $dumpfile("sim/tb_mac.vcd"); $dumpvars(0, tb_mac); end

    repeat (3) @(posedge clk);
    rst_n = 1;
    // reset value check
    assert (acc == 0 && sat == 0) else begin $error("bad reset value"); errors++; end

    r = 6;
    while (!$feof(fd) && r == 6) begin
      r = $fscanf(fd, "%h %h %h %h %h %h\n", f_en, f_clr, f_a, f_b, f_acc, f_sat);
      if (r == 6) begin
      @(negedge clk);              // drive away from the active edge
      en = f_en[0]; clr = f_clr[0]; a = f_a; b = f_b;
      @(posedge clk); #1;          // let the edge settle, then compare
      cycles++;
      if (sat) sat_cycles++;
      if (acc !== f_acc || sat !== f_sat[0]) begin
        errors++;
        if (errors <= 10)
          $display("MISMATCH cycle %0d: en=%0d clr=%0d a=%h b=%h | acc=%h exp=%h | sat=%0d exp=%0d",
                   cycles, en, clr, a, b, acc, f_acc, sat, f_sat[0]);
      end
      end
    end
    $fclose(fd);
    $display("[tb_mac] cycles=%0d errors=%0d cycles_with_sat=%0d", cycles, errors, sat_cycles);
    if (errors == 0 && cycles > 1000) $display("PASS tb_mac");
    else                              $display("FAIL tb_mac");
    $finish;
  end
endmodule
