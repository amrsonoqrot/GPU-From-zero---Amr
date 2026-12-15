// skew.sv - delay line that staggers the inputs of a systolic array
//
// Lane i is delayed by i cycles. Feeding row i of A (and column j of B) through
// lane i (lane j) makes A[i][k] and B[k][j] arrive at PE(i,j) on the same cycle.
// RST=0 for data lanes (no reset, so they map to plain registers/SRLs),
// RST=1 for control lanes (valid/clr), which get a synchronous reset to 0.
module skew #(
  parameter int N   = 4,
  parameter int W   = 16,
  parameter bit RST = 1'b0
) (
  input  logic           clk,
  input  logic           rst_n,
  input  logic [N*W-1:0] din,
  output logic [N*W-1:0] dout
);
  assign dout[W-1:0] = din[W-1:0];   // lane 0: no delay

  for (genvar i = 1; i < N; i++) begin : g_lane
    logic [W-1:0] sr [i];            // i-stage shift register
    always_ff @(posedge clk) begin
      if (RST && !rst_n) begin
        for (int s = 0; s < i; s++) sr[s] <= '0;
      end else begin
        sr[0] <= din[i*W +: W];
        for (int s = 1; s < i; s++) sr[s] <= sr[s-1];
      end
    end
    assign dout[i*W +: W] = sr[i-1];
  end
endmodule
