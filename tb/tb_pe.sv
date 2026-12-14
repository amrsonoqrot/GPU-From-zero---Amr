// tb_pe.sv - self-checking testbench for rtl/pe.sv against sw/golden/gen_pe_vectors.py
`timescale 1ns/1ps
module tb_pe;
  logic clk = 0, rst_n = 0;
  logic signed [15:0] a_in = 0, b_in = 0, a_out, b_out;
  logic valid_in = 0, clr_in = 0, valid_out, clr_out, sat;
  logic signed [31:0] acc;

  pe #(.IN_W(16), .ACC_W(32)) dut (.*);
  always #5 clk = ~clk;

  // invariant: forwarded data is exactly last cycle's input (checked independently of the vectors)
  logic [33:0] last_in;
  always @(posedge clk) begin
    if (rst_n) begin
      #1;
      assert ({valid_out, clr_out, a_out, b_out} == last_in)
        else $error("forwarding broke at %0t", $time);
    end
  end
  always @(posedge clk) last_in <= {valid_in, clr_in, a_in, b_in};

  integer fd, r, cycles = 0, errors = 0;
  logic [3:0] f_v, f_c, e_v, e_c, e_s;
  logic [15:0] f_a, f_b, e_a, e_b;
  logic [31:0] e_acc;
  string vec_file;

  initial begin
    if (!$value$plusargs("VEC=%s", vec_file)) vec_file = "sim/pe_vectors.txt";
    fd = $fopen(vec_file, "r");
    if (fd == 0) begin $display("FAIL: cannot open %s", vec_file); $finish; end
    if ($test$plusargs("WAVES")) begin $dumpfile("sim/tb_pe.vcd"); $dumpvars(0, tb_pe); end
    repeat (3) @(posedge clk);
    rst_n = 1;
    r = 10;
    while (!$feof(fd) && r == 10) begin
      r = $fscanf(fd, "%h %h %h %h %h %h %h %h %h %h\n",
                  f_v, f_c, f_a, f_b, e_v, e_c, e_a, e_b, e_acc, e_s);
      if (r == 10) begin
        @(negedge clk);
        valid_in = f_v[0]; clr_in = f_c[0]; a_in = f_a; b_in = f_b;
        @(posedge clk); #1;
        cycles++;
        if (valid_out !== e_v[0] || clr_out !== e_c[0] || a_out !== e_a || b_out !== e_b ||
            acc !== e_acc || sat !== e_s[0]) begin
          errors++;
          if (errors <= 10)
            $display("MISMATCH cycle %0d: out v=%0d c=%0d a=%h b=%h acc=%h sat=%0d | exp v=%0d c=%0d a=%h b=%h acc=%h sat=%0d",
                     cycles, valid_out, clr_out, a_out, b_out, acc, sat, e_v[0], e_c[0], e_a, e_b, e_acc, e_s[0]);
        end
      end
    end
    $fclose(fd);
    $display("[tb_pe] cycles=%0d errors=%0d", cycles, errors);
    if (errors == 0 && cycles > 1000) $display("PASS tb_pe");
    else                              $display("FAIL tb_pe");
    $finish;
  end
endmodule
