// 7495 4-bit shift register, synchronous twin.
module sn7495_sync (
  input  wire CLK,
  input  wire SER, A, B, C, D, MODE, CLK1_N, CLK2_N,
  output wire QA, QB, QC, QD
);
  reg [3:0] q = 4'd0; reg [3:0] dp = 4'd0; reg sp = 1'b0, mp = 1'b0;
  wire f1, f2, x1, x2;
  sync_edge e1 (.CLK(CLK), .PIN(CLK1_N), .RISE(x1), .FALL(f1));
  sync_edge e2 (.CLK(CLK), .PIN(CLK2_N), .RISE(x2), .FALL(f2));
  always @(posedge CLK) begin
    dp <= {D, C, B, A}; sp <= SER; mp <= MODE;
    if (f1 && !mp)     q <= {q[2:0], sp};
    else if (f2 && mp) q <= dp;
  end
  assign {QD, QC, QB, QA} = q;
endmodule
