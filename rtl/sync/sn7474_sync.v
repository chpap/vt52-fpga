// 7474 dual D flip-flop, synchronous twin. See sn7474.v for pin meanings.
module sn7474_sync (
  input  wire CLK,
  input  wire D1, CLK1, PRE1_N, CLR1_N,
  input  wire D2, CLK2, PRE2_N, CLR2_N,
  output wire Q1, Q1_N, Q2, Q2_N
);
  ttl_dff_pc_sync f1 (.CLK(CLK), .D(D1), .CK(CLK1), .PRE_N(PRE1_N), .CLR_N(CLR1_N), .Q(Q1), .Q_N(Q1_N));
  ttl_dff_pc_sync f2 (.CLK(CLK), .D(D2), .CK(CLK2), .PRE_N(PRE2_N), .CLR_N(CLR2_N), .Q(Q2), .Q_N(Q2_N));
endmodule

module ttl_dff_pc_sync (
  input  wire CLK, D, CK, PRE_N, CLR_N,
  output wire Q, Q_N
);
  reg q = 1'b0; reg dprev = 1'b0;
  wire rise, fall;
  sync_edge e (.CLK(CLK), .PIN(CK), .RISE(rise), .FALL(fall));
  // D must be taken from before the edge: keep last cycle's D.
  always @(posedge CLK) begin
    dprev <= D;
    if (!CLR_N)      q <= 1'b0;
    else if (!PRE_N) q <= 1'b1;
    else if (rise)   q <= dprev;
  end
  wire both = ~PRE_N & ~CLR_N;
  wire qe = !CLR_N ? 1'b0 : !PRE_N ? 1'b1 : q;
  assign Q   = both ? 1'b1 : qe;
  assign Q_N = both ? 1'b1 : ~qe;
endmodule
