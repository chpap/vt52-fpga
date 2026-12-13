// 74193 up/down counter, synchronous twin (MODULUS = 10 gives a 74192).
module sn74193_sync #(parameter MODULUS = 16) (
  input  wire CLK,
  input  wire UP, DOWN, LOAD_N, CLR,
  input  wire A, B, C, D,
  output wire QA, QB, QC, QD, CO_N, BO_N
);
  localparam [3:0] TOP = MODULUS - 1;
  reg [3:0] q = 4'd0; reg dnp = 1'b1, upp = 1'b1;
  wire ur, uf, dr, df;
  sync_edge eu (.CLK(CLK), .PIN(UP),   .RISE(ur), .FALL(uf));
  sync_edge ed (.CLK(CLK), .PIN(DOWN), .RISE(dr), .FALL(df));
  always @(posedge CLK) begin
    dnp <= DOWN; upp <= UP;
    if (CLR)          q <= 4'd0;
    else if (!LOAD_N) q <= {D, C, B, A};
    else if (ur && dnp) q <= (q == TOP) ? 4'd0 : q + 4'd1;
    else if (dr && upp) q <= (q == 4'd0) ? TOP : q - 4'd1;
  end
  wire [3:0] qe = CLR ? 4'd0 : !LOAD_N ? {D, C, B, A} : q;
  assign {QD, QC, QB, QA} = qe;
  assign CO_N = ~(~UP   & (qe == TOP));
  assign BO_N = ~(~DOWN & (qe == 4'd0));
endmodule
