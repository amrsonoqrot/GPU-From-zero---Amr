// mac.sv - signed fixed-point multiply-accumulate unit
//
// Number format (see docs/FIXED_POINT.md):
//   a, b   : Q8.8   signed, 16 bit
//   product: Q16.16 signed, 32 bit (exact, cannot overflow)
//   acc    : Q16.16 signed, ACC_W bit, saturating
//
// Pipeline (2 stages, shaped to map onto one DSP48E1: MREG then PREG):
//   stage 1: prod_q <= a * b
//   stage 2: acc    <= sat(clr ? prod : acc + prod)
// en marks a valid input; clr starts a new dot product with this input.
// Latency: an input sampled on edge t shows up in acc after edge t+1.
module mac #(
  parameter int IN_W  = 16,
  parameter int ACC_W = 32
) (
  input  logic                    clk,
  input  logic                    rst_n,
  input  logic                    en,
  input  logic                    clr,
  input  logic signed [IN_W-1:0]  a,
  input  logic signed [IN_W-1:0]  b,
  output logic signed [ACC_W-1:0] acc,
  output logic                    sat   // sticky: acc saturated since the last clr
);
  localparam int PROD_W = 2*IN_W;
  localparam logic signed [ACC_W-1:0] ACC_MAX = {1'b0, {(ACC_W-1){1'b1}}};
  localparam logic signed [ACC_W-1:0] ACC_MIN = {1'b1, {(ACC_W-1){1'b0}}};

  // Reset style (S3 synthesis finding): synchronous, active-low reset on control and
  // state only. The product register has no reset at all, so synthesis can pack it into
  // the DSP48E1's internal MREG; DSP registers only support synchronous resets.

  // ---------------- stage 1: multiply ----------------
  logic signed [PROD_W-1:0] prod_q;
  logic                     v1, clr1;
  always_ff @(posedge clk) begin
    if (!rst_n) begin
      v1   <= 1'b0;
      clr1 <= 1'b0;
    end else begin
      v1   <= en;
      clr1 <= clr;
    end
  end
  always_ff @(posedge clk) if (en) prod_q <= a * b;   // data: no reset

  // ---------------- stage 2: accumulate + saturate ----------------
  // One guard bit so an overflow of the ACC_W-bit add is visible.
  logic signed [ACC_W:0] base, sum;
  always_comb begin
    base = clr1 ? '0 : {acc[ACC_W-1], acc};
    sum  = base + {{(ACC_W+1-PROD_W){prod_q[PROD_W-1]}}, prod_q};
  end

  always_ff @(posedge clk) begin
    if (!rst_n) begin
      acc <= '0;
      sat <= 1'b0;
    end else if (v1) begin
      if (sum[ACC_W] != sum[ACC_W-1]) begin   // sign bits disagree: overflow
        acc <= sum[ACC_W] ? ACC_MIN : ACC_MAX;
        sat <= 1'b1;
      end else begin
        acc <= sum[ACC_W-1:0];
        sat <= clr1 ? 1'b0 : sat;
      end
    end
  end
endmodule
