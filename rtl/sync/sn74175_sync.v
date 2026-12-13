// 74175 quad D flip-flop, synchronous twin.
module sn74175_sync (
  input  wire CLK,
  input  wire [4:1] D, input wire CK, CLR_N,
  output wire [4:1] Q, Q_N
);
  reg [4:1] q = 4'd0, dp = 4'd0;
  wire rise, fall;
  sync_edge e (.CLK(CLK), .PIN(CK), .RISE(rise), .FALL(fall));
  always @(posedge CLK) begin
    dp <= D;
    if (!CLR_N) q <= 4'd0; else if (rise) q <= dp;
  end
  assign Q = CLR_N ? q : 4'd0;
  assign Q_N = ~Q;
endmodule
