`timescale 1ns/1ps
// Generic bipolar PROM / mask ROM, asynchronous read, tri-state (or open-collector) output.
// Used for:
//   * VT52 microcode PROMs 23-124A9..23-127A9: 512 x 4 (ADDR_W = 9, DATA_W = 4),
//     e.g. 82S131 / 74S571 class parts. (The 1978 maintenance manual instead describes
//     eight 256 x 4 parts for 1 KB; set ADDR_W = 8 for that build.)
//   * Character generator 23-002B4 (2608-class 1K x 8 mask ROM): ADDR_W = 10, DATA_W = 8.
// INIT is a $readmemh file, one word per line.
// CE_N is the AND of all active-low enables; OC = 1 makes 1-bits float (z) instead of driving.
module prom #(
  parameter ADDR_W = 9,
  parameter DATA_W = 4,
  parameter INIT   = "",
  parameter TACC   = 50,
  parameter OC     = 0
) (
  input  wire [ADDR_W-1:0] A,
  input  wire              CE_N,
  output wire [DATA_W-1:0] D
);
  reg [DATA_W-1:0] mem [0:(1<<ADDR_W)-1];
  integer i;
  // Blank (all ones) unless INIT is given. The fill and $readmemh are not
  // both done: yosys drops the contents when a fill is followed by a load.
  initial begin
    if (INIT != "") $readmemh(INIT, mem);
    else for (i = 0; i < (1<<ADDR_W); i = i + 1) mem[i] = {DATA_W{1'b1}};
  end
  wire [DATA_W-1:0] w = mem[A];
  genvar b;
  generate for (b = 0; b < DATA_W; b = b + 1) begin : g
    if (OC) begin : oc
      assign #TACC D[b] = (CE_N === 1'b0 && w[b] == 1'b0) ? 1'b0 : 1'bz;
    end else begin : ts
      assign #TACC D[b] = (CE_N === 1'b0) ? w[b] : 1'bz;
    end
  end endgenerate
endmodule
