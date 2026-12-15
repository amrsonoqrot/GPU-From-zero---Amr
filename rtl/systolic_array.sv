// systolic_array.sv - N x N output-stationary systolic array of PEs, with input skew
//
// Every cycle the caller presents one "k slice":
//   a_vec[i] = A[i][k] for each row i,  b_vec[j] = B[k][j] for each column j,
//   valid = this slice is real,  clr = this is k = 0 (start new results).
// The skew stage delays row i / column j by i / j cycles, so A[i][k] and B[k][j]
// meet inside PE(i,j). After the last slice, C[i][j] = sum_k A[i][k]*B[k][j]
// (Q16.16, saturating) sits in PE(i,j)'s accumulator.
// Latency from the last slice to the final result: 2*(N-1) + 2 cycles.
module systolic_array #(
  parameter int N     = 4,
  parameter int IN_W  = 16,
  parameter int ACC_W = 32
) (
  input  logic                    clk,
  input  logic                    rst_n,
  input  logic                    valid,
  input  logic                    clr,
  input  logic [N*IN_W-1:0]       a_vec,   // a_vec[i*IN_W +: IN_W] = A[i][k]
  input  logic [N*IN_W-1:0]       b_vec,   // b_vec[j*IN_W +: IN_W] = B[k][j]
  output logic [N*N*ACC_W-1:0]    c_flat,  // C[i][j] at ((i*N)+j)*ACC_W
  output logic [N*N-1:0]          sat_flat // sat flag of PE(i,j) at bit i*N+j
);
  // ---- skew the edges ----
  logic [N*IN_W-1:0] a_sk, b_sk;
  logic [N*2-1:0]    ctl_in, ctl_sk;     // per row: {clr, valid}

  for (genvar i = 0; i < N; i++) begin : g_ctl
    assign ctl_in[i*2 +: 2] = {clr, valid};
  end

  skew #(.N(N), .W(IN_W), .RST(1'b0)) u_skew_a   (.clk, .rst_n, .din(a_vec),  .dout(a_sk));
  skew #(.N(N), .W(IN_W), .RST(1'b0)) u_skew_b   (.clk, .rst_n, .din(b_vec),  .dout(b_sk));
  skew #(.N(N), .W(2),    .RST(1'b1)) u_skew_ctl (.clk, .rst_n, .din(ctl_in), .dout(ctl_sk));

  // ---- the grid ----
  // a_h[i][j]: A entering PE(i,j) from the left; b_v[i][j]: B entering PE(i,j) from above
  logic signed [IN_W-1:0] a_h [N][N+1];
  logic signed [IN_W-1:0] b_v [N+1][N];
  logic                   v_h [N][N+1];
  logic                   c_h [N][N+1];

  for (genvar i = 0; i < N; i++) begin : g_edge
    assign a_h[i][0] = a_sk[i*IN_W +: IN_W];
    assign v_h[i][0] = ctl_sk[i*2];
    assign c_h[i][0] = ctl_sk[i*2+1];
    assign b_v[0][i] = b_sk[i*IN_W +: IN_W];
  end

  for (genvar i = 0; i < N; i++) begin : g_row
    for (genvar j = 0; j < N; j++) begin : g_col
      pe #(.IN_W(IN_W), .ACC_W(ACC_W)) u_pe (
        .clk, .rst_n,
        .a_in(a_h[i][j]), .b_in(b_v[i][j]), .valid_in(v_h[i][j]), .clr_in(c_h[i][j]),
        .a_out(a_h[i][j+1]), .b_out(b_v[i+1][j]), .valid_out(v_h[i][j+1]), .clr_out(c_h[i][j+1]),
        .acc(c_flat[(i*N+j)*ACC_W +: ACC_W]), .sat(sat_flat[i*N+j])
      );
    end
  end
endmodule
