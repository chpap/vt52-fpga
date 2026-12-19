// prom_sync -- PROM / mask ROM for the synchronous build: rtl/mem/prom.v plus
// the common clock CLK. REG_READ = 0 reads asynchronously, like prom.v without
// its TACC delay (on an FPGA: LUT ROM). REG_READ = 1 reads through a register
// on CLK, one CLK of latency (36 ns at 27.648 MHz), so the ROM maps to block
// RAM; it stands in for the real part's access time (the 6306 microcode PROMs
// are about 50 ns, the 2608 character ROM 450 ns).
// CE_N gates the output, as in prom.v: 1s (OC = 1) or z when deselected.
`timescale 1ns/1ps
module prom_sync #(
  parameter ADDR_W   = 9,
  parameter DATA_W   = 4,
  parameter INIT     = "",
  parameter OC       = 0,
  parameter REG_READ = 0
) (
  input  wire              CLK,
  input  wire [ADDR_W-1:0] A,
  input  wire              CE_N,
  output wire [DATA_W-1:0] D
);
  // Blank (all ones) unless INIT is given (fill and load not both: see prom.v).
  // The registered version asks for block RAM even for small ROMs (512 x 4),
  // which yosys and XST would otherwise build from LUTs.
  wire [DATA_W-1:0] w;
  integer i;
  generate if (REG_READ) begin : reg_read
    (* rom_style = "block", ram_style = "block" *)
    reg [DATA_W-1:0] mem [0:(1<<ADDR_W)-1];
    initial begin
      if (INIT != "") $readmemh(INIT, mem);
      else for (i = 0; i < (1<<ADDR_W); i = i + 1) mem[i] = {DATA_W{1'b1}};
    end
    reg [DATA_W-1:0] r = {DATA_W{1'b1}};
    always @(posedge CLK) r <= mem[A];
    assign w = r;
  end else begin : async_read
    reg [DATA_W-1:0] mem [0:(1<<ADDR_W)-1];
    initial begin
      if (INIT != "") $readmemh(INIT, mem);
      else for (i = 0; i < (1<<ADDR_W); i = i + 1) mem[i] = {DATA_W{1'b1}};
    end
    assign w = mem[A];
  end endgenerate
  assign D = (CE_N == 1'b0) ? w : (OC ? {DATA_W{1'b1}} : {DATA_W{1'bz}});
endmodule
