// 2102 1K x 1 static RAM, synchronous twin: writes happen on CLK while CE and R/W are
// both low (so a write pulse must span at least one CLK edge). Reads are asynchronous
// (map to distributed RAM), or registered if REG_READ = 1 (block RAM, one CLK latency).
// ZOUT = 0 drives DOUT high instead of z while deselected, for wired-AND buses on an FPGA.
module i2102_sync #(parameter INIT = "", parameter REG_READ = 0, parameter ZOUT = 1) (
  input  wire CLK,
  input  wire [9:0] A, input wire CE_N, RW_N, DIN,
  output wire DOUT
);
  reg mem [0:1023];
  integer i;
  initial begin
    for (i = 0; i < 1024; i = i + 1) mem[i] = 1'b0;
    if (INIT != "") $readmemb(INIT, mem);
  end
  always @(posedge CLK) if (!CE_N && !RW_N) mem[A] <= DIN;
  reg r = 1'b0;
  always @(posedge CLK) r <= mem[A];
  wire d = REG_READ ? r : mem[A];
  assign DOUT = (!CE_N && RW_N) ? d : (ZOUT ? 1'bz : 1'b1);
endmodule
