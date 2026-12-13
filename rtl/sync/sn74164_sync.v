// 74164 8-bit SIPO shift register, synchronous twin.
module sn74164_sync (
  input  wire CLK,
  input  wire A, B, CK, CLR_N,
  output wire QA, QB, QC, QD, QE, QF, QG, QH
);
  reg [7:0] q = 8'd0; reg sp = 1'b0;
  wire rise, fall;
  sync_edge e (.CLK(CLK), .PIN(CK), .RISE(rise), .FALL(fall));
  always @(posedge CLK) begin
    sp <= A & B;
    if (!CLR_N) q <= 8'd0;
    else if (rise) q <= {q[6:0], sp};
  end
  assign {QH, QG, QF, QE, QD, QC, QB, QA} = CLR_N ? q : 8'd0;
endmodule
