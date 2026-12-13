// 74161 synchronous 4-bit counter, synchronous twin (SYNC_CLR = 1 gives a 74163).
module sn74161_sync #(parameter SYNC_CLR = 0) (
  input  wire CLK,
  input  wire CK, CLR_N, LOAD_N, ENP, ENT,
  input  wire A, B, C, D,
  output wire QA, QB, QC, QD, RCO
);
  reg [3:0] q = 4'd0;
  reg [3:0] dp = 4'd0; reg ldp = 1'b1, enpp = 1'b0, entp = 1'b0, clrp = 1'b1;
  wire rise, fall;
  sync_edge e (.CLK(CLK), .PIN(CK), .RISE(rise), .FALL(fall));
  always @(posedge CLK) begin
    dp <= {D, C, B, A}; ldp <= LOAD_N; enpp <= ENP; entp <= ENT; clrp <= CLR_N;
    if (!SYNC_CLR && !CLR_N) q <= 4'd0;
    else if (rise) begin
      if (SYNC_CLR && !clrp) q <= 4'd0;
      else if (!ldp)         q <= dp;
      else if (enpp && entp) q <= q + 4'd1;
    end
  end
  wire [3:0] qe = (!SYNC_CLR && !CLR_N) ? 4'd0 : q;
  assign {QD, QC, QB, QA} = qe;
  assign RCO = ENT & (qe == 4'hF);
endmodule
