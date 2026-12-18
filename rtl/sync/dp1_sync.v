// dp1_sync.v -- VT52 DATA PATHS, MEMORY AND DECODERS board 5411745, sheet 2 of 5 ("DP1").
//
// Structural netlist traced from drawing MP00035 page 14 (D-CS-5411745-0-1
// rev J). ICs are instances named by E-number; nets carry the schematic names.
// Edge connector pins (J1, J2, J6, J7) and cross-sheet signals are ports.
//
// Synchronous twin of rtl/boards/dp1.v, for FPGAs: the 7495s and 2102s are the
// rtl/sync twins on the common clock CLK (2 x dot clock). The RAMs read through
// a register (REG_READ = 1, so they map to block RAM) and drive 1 when
// deselected; the two chips of a bit are ANDed, as the floating bus reads high.
//
// Contents of the sheet:
//   E46..E52   2102 page 1 RAM (DP3-PAGE 1 SEL L), one chip per bit DI6..DI0
//   E39..E45   2102 page 2 RAM (DP3-PAGE 2 SEL L), same bits; not fitted on the
//              VT51 (parameter PAGE2 = 0)
//   E38        74157 address mux: picks A0/A1/A4/A5 = Y3/Y2/X5/X4 for columns
//              0-63, or 1/1/Y3/Y2 above (X6 set) or on the scratchpad rows (Y3 Y2 = 11)
//   E32        74H50 section 2: E38 select = ~((Y2 & Y3) | X6)
//   E33, E26   7495 memory buffer, loaded on the falling edge of T2H (pin 8,
//              mode pin 6 held high by R13): RAM bits 3-6 -> DO3-DO6 (E33);
//              bits 0-2 -> DO0-DO2 and DP3-CURSOR H -> DP1-B CURSOR H (E26)
//
// RAM pins: A0..A9 = 8, 4, 5, 6, 7, 2, 1, 16, 15, 14; R/W 3 (DP2-LD RAM L);
// CE 13; DIN 11 (DI bus from J2); DOUT 12. Every RAM chip sees the same
// address bus, so the order of the address lines on the pins does not change
// the behaviour. The two chips of a bit share one DOUT net into the buffer;
// with neither page selected it floats, and the 7495 input reads it high
// (modelled with tri1).
//
// MAME's vt50.cpp (translate_xy) gives the same address map:
//   columns 0-63:  y3 y2 y1 y0 x5 x4 x3 x2 x1 x0
//   columns 64-79:  1  1 y1 y0 y3 y2 x3 x2 x1 x0   (and the scratchpad rows)
// where its y0..y3 are this sheet's DP3-Y0..Y3 (the VT52's Y register bits
// 1-4; Y bit 0 picks the page on DP3).

`timescale 1ns/1ps

module dp1_sync #(
  parameter PAGE2 = 1,                  // 0 = VT51 (E39..E45 not fitted)
  parameter REG_READ = 1,               // 1 = block RAM (one CLK read latency)
  parameter RAM_PACK = 0                // 1 = each page's seven 2102s as one 1K x 7 memory
) (
  input  wire CLK,                      // common system clock (2x dot clock)
  // from DP3
  input  wire DP3_PAGE1_SEL_L,
  input  wire DP3_PAGE2_SEL_L,
  input  wire [6:0] DP3_X,              // DP3-X0..X6
  input  wire [3:0] DP3_Y,              // DP3-Y0..Y3
  input  wire DP3_CURSOR_H,
  // from DP2
  input  wire DP2_LD_RAM_L,
  // J1-9 from RUT1
  input  wire T2H,
  // J2: DI bus from RUT2 (RAM data in)
  input  wire [6:0] DI,                 // J2-42,35,34,27,26,21,20 (DI0..DI6)
  // J2 / J6 / J7: memory buffer
  output wire [6:0] DO,                 // DO0..DO6
  output wire DP1_B_CURSOR_H,
  // test points
  output wire DP1_A0, DP1_A1, DP1_A4, DP1_A5
);

  wire HI = 1'b1;
  wire LO = 1'b0;

  // ---------------------------------------------------------------- pull-ups
  wire r10 = 1'b1;                      // R10 4.7K to +5 V (E38 A0, A3)
  wire r13 = 1'b1;                      // R13 1K to +5 V (7495 MODE)
  wire [6:0] do_p1, do_p2;              // RAM DOUT per page (1 when deselected)
  wire [6:0] ram_do = do_p1 & do_p2;

  // ---------------------------------------------------------------- E32 74H50
  // 4,5 = Y3, Y2; 2,3 = X6 -> 6 = E38 select (high: X/Y normal map)
  wire e32_6, nc_e32_8;
  sn74h50 E32 (
    .A1(LO), .B1(LO), .C1(LO), .D1(LO), .X1(LO), .Y1(nc_e32_8),   // section 1: other sheet
    .A2(DP3_Y[3]), .B2(DP3_Y[2]), .C2(DP3_X[6]), .D2(DP3_X[6]), .Y2(e32_6)
  );

  // ---------------------------------------------------------------- E38 74157
  //   section 1 (2,3->4):   A = R10,  B = Y3 -> DP1-A0
  //   section 2 (5,6->7):   A = Y3,   B = X5 -> DP1-A4
  //   section 3 (11,10->9): A = Y2,   B = X4 -> DP1-A5
  //   section 4 (14,13->12): A = R10, B = Y2 -> DP1-A1
  sn74157 E38 (
    .A({r10,      DP3_Y[2], DP3_Y[3], r10}),
    .B({DP3_Y[2], DP3_X[4], DP3_X[5], DP3_Y[3]}),
    .S(e32_6), .G_N(LO),
    .Y({DP1_A1, DP1_A5, DP1_A4, DP1_A0})
  );

  // ---------------------------------------------------------------- RAM
  // address bus, A9..A0 = pins 14, 15, 16, 1, 2, 7, 6, 5, 4, 8
  wire [9:0] ra = {DP3_X[0], DP3_X[1], DP3_X[2], DP3_X[3], DP1_A5, DP1_A4,
                   DP3_Y[0], DP3_Y[1], DP1_A1, DP1_A0};

  // RAM_PACK = 1: the seven chips of a page share every pin but DIN/DOUT, so
  // they behave as one 1K x 7 RAM; written that way it takes one block RAM per
  // page instead of one per chip (same function as the instances below).
  generate if (RAM_PACK) begin : packed
    reg [6:0] mem_p1 [0:1023];
    reg [6:0] mem_p2 [0:1023];
    reg [6:0] r_p1 = 7'h00, r_p2 = 7'h00;
    integer i;
    initial for (i = 0; i < 1024; i = i + 1) begin mem_p1[i] = 7'h00; mem_p2[i] = 7'h00; end
    always @(posedge CLK) begin
      if (!DP3_PAGE1_SEL_L && !DP2_LD_RAM_L) mem_p1[ra] <= DI;
      r_p1 <= mem_p1[ra];
    end
    wire [6:0] d_p1 = REG_READ ? r_p1 : mem_p1[ra];
    assign do_p1 = (!DP3_PAGE1_SEL_L && DP2_LD_RAM_L) ? d_p1 : 7'h7F;
    if (PAGE2) begin : page2
      always @(posedge CLK) begin
        if (!DP3_PAGE2_SEL_L && !DP2_LD_RAM_L) mem_p2[ra] <= DI;
        r_p2 <= mem_p2[ra];
      end
      wire [6:0] d_p2 = REG_READ ? r_p2 : mem_p2[ra];
      assign do_p2 = (!DP3_PAGE2_SEL_L && DP2_LD_RAM_L) ? d_p2 : 7'h7F;
    end else begin : no_page2
      assign do_p2 = 7'h7F;
    end
  end else begin : chips
    // page 1: E52 (bit 0) .. E46 (bit 6)
    i2102_sync #(.REG_READ(REG_READ), .ZOUT(0)) E46 (.CLK(CLK), .A(ra), .CE_N(DP3_PAGE1_SEL_L), .RW_N(DP2_LD_RAM_L), .DIN(DI[6]), .DOUT(do_p1[6]));
    i2102_sync #(.REG_READ(REG_READ), .ZOUT(0)) E47 (.CLK(CLK), .A(ra), .CE_N(DP3_PAGE1_SEL_L), .RW_N(DP2_LD_RAM_L), .DIN(DI[5]), .DOUT(do_p1[5]));
    i2102_sync #(.REG_READ(REG_READ), .ZOUT(0)) E48 (.CLK(CLK), .A(ra), .CE_N(DP3_PAGE1_SEL_L), .RW_N(DP2_LD_RAM_L), .DIN(DI[4]), .DOUT(do_p1[4]));
    i2102_sync #(.REG_READ(REG_READ), .ZOUT(0)) E49 (.CLK(CLK), .A(ra), .CE_N(DP3_PAGE1_SEL_L), .RW_N(DP2_LD_RAM_L), .DIN(DI[3]), .DOUT(do_p1[3]));
    i2102_sync #(.REG_READ(REG_READ), .ZOUT(0)) E50 (.CLK(CLK), .A(ra), .CE_N(DP3_PAGE1_SEL_L), .RW_N(DP2_LD_RAM_L), .DIN(DI[2]), .DOUT(do_p1[2]));
    i2102_sync #(.REG_READ(REG_READ), .ZOUT(0)) E51 (.CLK(CLK), .A(ra), .CE_N(DP3_PAGE1_SEL_L), .RW_N(DP2_LD_RAM_L), .DIN(DI[1]), .DOUT(do_p1[1]));
    i2102_sync #(.REG_READ(REG_READ), .ZOUT(0)) E52 (.CLK(CLK), .A(ra), .CE_N(DP3_PAGE1_SEL_L), .RW_N(DP2_LD_RAM_L), .DIN(DI[0]), .DOUT(do_p1[0]));

    // page 2: E45 (bit 0) .. E39 (bit 6), deleted for the VT51
    if (PAGE2) begin : page2
      i2102_sync #(.REG_READ(REG_READ), .ZOUT(0)) E39 (.CLK(CLK), .A(ra), .CE_N(DP3_PAGE2_SEL_L), .RW_N(DP2_LD_RAM_L), .DIN(DI[6]), .DOUT(do_p2[6]));
      i2102_sync #(.REG_READ(REG_READ), .ZOUT(0)) E40 (.CLK(CLK), .A(ra), .CE_N(DP3_PAGE2_SEL_L), .RW_N(DP2_LD_RAM_L), .DIN(DI[5]), .DOUT(do_p2[5]));
      i2102_sync #(.REG_READ(REG_READ), .ZOUT(0)) E41 (.CLK(CLK), .A(ra), .CE_N(DP3_PAGE2_SEL_L), .RW_N(DP2_LD_RAM_L), .DIN(DI[4]), .DOUT(do_p2[4]));
      i2102_sync #(.REG_READ(REG_READ), .ZOUT(0)) E42 (.CLK(CLK), .A(ra), .CE_N(DP3_PAGE2_SEL_L), .RW_N(DP2_LD_RAM_L), .DIN(DI[3]), .DOUT(do_p2[3]));
      i2102_sync #(.REG_READ(REG_READ), .ZOUT(0)) E43 (.CLK(CLK), .A(ra), .CE_N(DP3_PAGE2_SEL_L), .RW_N(DP2_LD_RAM_L), .DIN(DI[2]), .DOUT(do_p2[2]));
      i2102_sync #(.REG_READ(REG_READ), .ZOUT(0)) E44 (.CLK(CLK), .A(ra), .CE_N(DP3_PAGE2_SEL_L), .RW_N(DP2_LD_RAM_L), .DIN(DI[1]), .DOUT(do_p2[1]));
      i2102_sync #(.REG_READ(REG_READ), .ZOUT(0)) E45 (.CLK(CLK), .A(ra), .CE_N(DP3_PAGE2_SEL_L), .RW_N(DP2_LD_RAM_L), .DIN(DI[0]), .DOUT(do_p2[0]));
    end else begin : no_page2
      assign do_p2 = 7'h7F;
    end
  end endgenerate

  // ---------------------------------------------------------------- memory buffer
  // 7495 pins: SER 1 and CLK1 9 open (read high), MODE 6 = R13, CLK2 8 = T2H.
  sn7495_sync E33 (.CLK(CLK),
    .SER(HI), .A(ram_do[3]), .B(ram_do[4]), .C(ram_do[5]), .D(ram_do[6]),
    .MODE(r13), .CLK1_N(HI), .CLK2_N(T2H),
    .QA(DO[3]), .QB(DO[4]), .QC(DO[5]), .QD(DO[6])
  );
  sn7495_sync E26 (.CLK(CLK),
    .SER(HI), .A(ram_do[0]), .B(ram_do[1]), .C(ram_do[2]), .D(DP3_CURSOR_H),
    .MODE(r13), .CLK1_N(HI), .CLK2_N(T2H),
    .QA(DO[0]), .QB(DO[1]), .QC(DO[2]), .QD(DP1_B_CURSOR_H)
  );

endmodule
