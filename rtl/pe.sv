// pe.sv - processing element for an output-stationary systolic array
//
// Each PE owns one output element C[i][j]. Every cycle it:
//   - multiplies the A value arriving from the left by the B value arriving from above
//     and accumulates the product into its own MAC (rtl/mac.sv),
//   - forwards A to the right neighbour and B to the neighbour below, one cycle later.
// valid/clr travel with A (left to right): the skew logic makes A[i][k] and B[k][j]
// arrive at PE(i,j) on the same cycle, so one control path is enough.
module pe #(
  parameter int IN_W  = 16,
  parameter int ACC_W = 32
) (
  input  logic                    clk,
  input  logic                    rst_n,
  // from the left / from above
  input  logic signed [IN_W-1:0]  a_in,
  input  logic signed [IN_W-1:0]  b_in,
  input  logic                    valid_in,
  input  logic                    clr_in,
  // to the right / to below
  output logic signed [IN_W-1:0]  a_out,
  output logic signed [IN_W-1:0]  b_out,
  output logic                    valid_out,
  output logic                    clr_out,
  // result
  output logic signed [ACC_W-1:0] acc,
  output logic                    sat
);
  // forwarding registers: one cycle per hop, this is what makes the array "systolic"
  // control is reset (synchronously); data is not, it is ignored until valid says so
  always_ff @(posedge clk) begin
    if (!rst_n) begin
      valid_out <= 1'b0;
      clr_out   <= 1'b0;
    end else begin
      valid_out <= valid_in;
      clr_out   <= clr_in;
    end
  end
  always_ff @(posedge clk) begin
    a_out <= a_in;
    b_out <= b_in;
  end

  mac #(.IN_W(IN_W), .ACC_W(ACC_W)) u_mac (
    .clk(clk), .rst_n(rst_n),
    .en(valid_in), .clr(clr_in), .a(a_in), .b(b_in),
    .acc(acc), .sat(sat)
  );
endmodule
