// Edge detector for a chip clock pin sampled on the system clock.
module sync_edge (
  input  wire CLK, input wire PIN,
  output wire RISE, output wire FALL
);
  reg p = 1'b0;
  always @(posedge CLK) p <= PIN;
  assign RISE =  PIN & ~p;
  assign FALL = ~PIN &  p;
endmodule
