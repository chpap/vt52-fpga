// rut3_sync.v -- VT52 ROM, UART & TIMING board 5411743, sheet 4 of 4 ("RUT3").
//
// Synchronous twin of rtl/boards/rut3.v, for FPGAs (generated from it, then
// edited by hand). Same chips and nets; the counters and flip-flops are the
// rtl/sync twins on the common clock CLK (2 x dot clock), pull-up nets are plain
// wires, and a released open-collector or jumper line reads 1.
//
// Structural netlist traced from drawing MP00035 page 21 (D-CS-5411743-0-1
// rev L): the microcode ROM, the program counter and the jump logic.
// ICs are instances named by E-number; nets carry the schematic names.
//
// Contents of the sheet:
//   E26,E29   512x4 PROMs, pages 1-2 (23-125A9 high nibble, 23-124A9 low)
//   E21,E37   512x4 PROMs, pages 3-4 (23-127A9 high nibble, 23-126A9 low)
//   E17,E23,E33,E43  256x4 sockets for the alternative ROM set: empty on a
//             VT52 with the 512x4 set, so not instantiated
//   R1-R8     1K pull-ups on the open-collector PROM outputs -> ROM bits A..H
//             (A = bit 7 ... H = bit 0)
//   E45,E46   74161 PC 0-3 and 4-7; load the jump target from ROM bits
//   E38       74161 PC 8 (R0) and PC 10 (R1, the drawing's TP name); loads the
//             page from E42
//   E42       2-bit ripple page counter, stepped by IROM or a PC carry at TH
//   E34,E30,W1  page/chip-enable decode (W1 = program word length)
//   E12,E14   flag test flip-flop: set at TW by A=0, H=1; cleared at TE / INIT
//   E31,E22   PC CLK L = TH, or TJ while testing; E22 samples FLAG L and
//             drives LD PC L through W12
//   E25       BB, BC buffers of ROM bits B, C
//
// The PROM letters A..H, I are taken as address bits A0..A8 of the 512x4
// part (pins 5,6,7,4,3,2,1,15,14), wired to PC0..PC8. That is the order in
// which the 23-12xA9 dumps were read, and the order MAME uses; the bus wiring
// itself is too dense on the scan to follow line by line.
//
// Gates of E12, E14, E22, E25, E30, E31 and E34 drawn on RUT1/RUT2 are tied
// off here, as on those sheets.
//
// Jumpers (1 = inserted): W1 out on VT52/VT55 (program over 512 words),
// in on VT51. W12 in (connects the jump flip-flop to LD PC L).

`timescale 1ns/1ps

module rut3_sync #(
  parameter W1  = 0,
  parameter W12 = 1,
  parameter ROM_E29 = "../roms/23-124a9.hex",   // pages 1-2, bits E-H
  parameter ROM_E26 = "../roms/23-125a9.hex",   // pages 1-2, bits A-D
  parameter ROM_E37 = "../roms/23-126a9.hex",   // pages 3-4, bits E-H
  parameter ROM_E21 = "../roms/23-127a9.hex",   // pages 3-4, bits A-D
  parameter ROM_REG = 0                         // 1 = PROMs in block RAM (one CLK read latency)
) (
  input  wire CLK,              // common system clock (2x dot clock)
  // from RUT1
  input  wire RUT1_TE,
  input  wire RUT1_TW,
  input  wire RUT1_TH,
  input  wire RUT1_TJ,
  input  wire RUT1_INIT_L,
  input  wire RUT1_BINIT_L,
  // J2: DP board
  input  wire FLAG_L,           // J2-53  jump condition (low = take the jump)
  input  wire IROM,             // J2-51  step the ROM page (active low)
  output wire A,                // J2-47  ROM bit 7 (also RUT3-A)
  output wire D,                // J2-25  ROM bit 4
  output wire E,                // J2-28  ROM bit 3
  output wire F,                // J2-33  ROM bit 2
  output wire G,                // J2-36  ROM bit 1
  output wire H,                // J2-41  ROM bit 0 (also RUT3-H)
  output wire BB,               // J2-48  ROM bit 6, buffered
  output wire BC,               // J2-49  ROM bit 5, buffered
  // to RUT2
  output wire RUT3_B,           // ROM bit 6
  output wire RUT3_C,           // ROM bit 5
  // test points
  output wire [9:0] PC,         // TP-PC0..PC8, PC9 (= ROM page select)
  output wire LD_PC_L,          // TP LD PC L
  output wire PC_CLK_L          // TP PC CLK L
);

  wire HI = 1'b1;
  wire LO = 1'b0;

  // ---------------------------------------------------------------- ROM
  wire [7:0] rom;               // R1..R8: rom[7] = A ... rom[0] = H
  wire pc9;                     // E34-8, TP-PC9: ROM page-pair select
  wire pc9_n;                   // E30-6
  wire [8:0] ra = PC[8:0];      // PROM A0..A8 (letters A..H, I)

  // Open-collector outputs wire-ANDed on the R1..R8 pull-ups: a disabled PROM reads 1s.
  wire [3:0] d29, d26, d37, d21;
  prom_sync #(.ADDR_W(9), .DATA_W(4), .INIT(ROM_E29), .REG_READ(ROM_REG)) E29 (.CLK(CLK), .A(ra), .CE_N(1'b0), .D(d29));
  prom_sync #(.ADDR_W(9), .DATA_W(4), .INIT(ROM_E26), .REG_READ(ROM_REG)) E26 (.CLK(CLK), .A(ra), .CE_N(1'b0), .D(d26));
  prom_sync #(.ADDR_W(9), .DATA_W(4), .INIT(ROM_E37), .REG_READ(ROM_REG)) E37 (.CLK(CLK), .A(ra), .CE_N(1'b0), .D(d37));
  prom_sync #(.ADDR_W(9), .DATA_W(4), .INIT(ROM_E21), .REG_READ(ROM_REG)) E21 (.CLK(CLK), .A(ra), .CE_N(1'b0), .D(d21));
  assign rom[3:0] = (pc9 ? 4'hF : d29) & (pc9_n ? 4'hF : d37);
  assign rom[7:4] = (pc9 ? 4'hF : d26) & (pc9_n ? 4'hF : d21);

  assign A = rom[7];  assign RUT3_B = rom[6];  assign RUT3_C = rom[5];  assign D = rom[4];
  assign E = rom[3];  assign F = rom[2];       assign G = rom[1];       assign H = rom[0];

  // E25 74H11: 3,4,5->6 BB; 1,2,13->12 BC (R36 holds the spare inputs high)
  wire r36 = 1'b1;
  wire nc_e25_8;
  sn74h11 E25 (
    .A1(r36),    .B1(r36), .C1(RUT3_C), .Y1(BC),
    .A2(r36),    .B2(RUT3_B), .C2(r36), .Y2(BB),
    .A3(HI),     .B3(HI),  .C3(HI),     .Y3(nc_e25_8)      // RUT1 (VERT H)
  );

  // ---------------------------------------------------------------- flag test FF
  // E12/E14 form a gate latch; on an FPGA its feedback comes from a copy of the
  // output registered on CLK, so there is no combinational loop (see rut1_sync).
  wire e12_3, e12_6, e12_8, e14_12, e14_8, nc_e12_11, nc_e14_6;
  reg flag_q = 1'b1;
  always @(posedge CLK) flag_q <= e12_6;
  // E12 7400: 1,2->3 ~A; 4,5->6 flag FF; 9,10->8 ~TE; 12,13->11 spare
  sn7400 E12 (
    .A1(A),       .B1(A),       .Y1(e12_3),
    .A2(e14_8),   .B2(e14_12),  .Y2(e12_6),
    .A3(RUT1_TE), .B3(RUT1_TE), .Y3(e12_8),
    .A4(HI),      .B4(HI),      .Y4(nc_e12_11)
  );
  // E14 74H10: 1,2,13->12 set at TW when A=0, H=1; 9,10,11->8 clear (3,4,5 on RUT1)
  sn74h10 E14 (
    .A1(H),     .B1(RUT1_TW), .C1(e12_3),       .Y1(e14_12),
    .A2(HI),    .B2(HI),      .C2(HI),          .Y2(nc_e14_6),
    .A3(e12_8), .B3(flag_q),  .C3(RUT1_INIT_L), .Y3(e14_8)   // feedback via flag_q
  );

  // ---------------------------------------------------------------- PC clock and jump
  // E31 74H50 section 1: PC CLK L = ~((TH & TH) | (TJ & flag test))
  wire nc_e31_6;
  sn74h50 E31 (
    .A1(RUT1_TH), .B1(RUT1_TH), .C1(RUT1_TJ), .D1(e12_6), .X1(LO), .Y1(PC_CLK_L),
    .A2(LO), .B2(LO), .C2(LO), .D2(LO), .Y2(nc_e31_6)                  // RUT2
  );

  // E22 1-6: samples FLAG L at the end of TH; preset (no jump) unless testing
  wire r38 = 1'b1;
  wire jump_q, jump_q_n, nc_e22_9, nc_e22_8;
  sn7474_sync E22 (.CLK(CLK),
    .D1(FLAG_L), .CLK1(PC_CLK_L), .PRE1_N(e12_6), .CLR1_N(r38),
    .D2(LO),     .CLK2(LO),       .PRE2_N(HI),    .CLR2_N(HI),         // RUT1 (TSC)
    .Q1(jump_q), .Q1_N(jump_q_n), .Q2(nc_e22_9),  .Q2_N(nc_e22_8)
  );
  wire ld_pc_l;
  assign ld_pc_l = W12 ? jump_q : 1'b1;
  assign LD_PC_L = ld_pc_l;

  // ---------------------------------------------------------------- program counter
  wire r12 = 1'b1;                                   // E45 count enables
  wire e45_co, e46_co, e38_co;
  wire pc10;                                  // E38 R1
  wire e38_r2, e38_r3;
  wire pg0, pg0_n, pg1, pg1_n;                // E42 page counter

  sn74161_sync E45 (.CLK(CLK),
    .CK(PC_CLK_L), .CLR_N(RUT1_BINIT_L), .LOAD_N(ld_pc_l), .ENP(r12), .ENT(r12),
    .A(H), .B(G), .C(F), .D(E),
    .QA(PC[0]), .QB(PC[1]), .QC(PC[2]), .QD(PC[3]), .RCO(e45_co)
  );
  sn74161_sync E46 (.CLK(CLK),
    .CK(PC_CLK_L), .CLR_N(RUT1_BINIT_L), .LOAD_N(ld_pc_l), .ENP(e45_co), .ENT(e45_co),
    .A(D), .B(RUT3_C), .C(RUT3_B), .D(A),
    .QA(PC[4]), .QB(PC[5]), .QC(PC[6]), .QD(PC[7]), .RCO(e46_co)
  );
  // E38: D2, D3 open (high); R2, R3 unused
  sn74161_sync E38 (.CLK(CLK),
    .CK(PC_CLK_L), .CLR_N(RUT1_BINIT_L), .LOAD_N(ld_pc_l), .ENP(e46_co), .ENT(e46_co),
    .A(pg0), .B(pg1), .C(HI), .D(HI),
    .QA(PC[8]), .QB(pc10), .QC(e38_r2), .QD(e38_r3), .RCO(e38_co)
  );

  // E34 7400: 1,2->3 carry at TH; 12,13->11 page clock; 4,5->6 and 9,10->8 PC9
  wire w1_n;                                  // R9, TP PAGE CTRL B
  wire page_ctrl_a = 1'b1;                           // R10, TP PAGE CTRL A
  assign w1_n = W1 ? 1'b0 : 1'b1;
  wire e34_3, e34_6, e42_clk;
  sn7400 E34 (
    .A1(RUT1_TH), .B1(e46_co),      .Y1(e34_3),
    .A2(pc10),    .B2(w1_n),        .Y2(e34_6),
    .A3(page_ctrl_a), .B3(e34_6),   .Y3(pc9),
    .A4(IROM),    .B4(e34_3),       .Y4(e42_clk)
  );
  assign PC[9] = pc9;

  // E30 4,5->6: ~PC10 enables pages 3-4 (other gates on RUT1)
  wire nc_e30_3, nc_e30_8, nc_e30_11;
  sn7400 E30 (
    .A1(HI),   .B1(HI),   .Y1(nc_e30_3),      // RUT1 (B INIT L)
    .A2(pc10), .B2(pc10), .Y2(pc9_n),
    .A3(HI),   .B3(HI),   .Y3(nc_e30_8),      // RUT1
    .A4(HI),   .B4(HI),   .Y4(nc_e30_11)      // RUT1
  );

  // E42: 8-13 page bit 0, toggles on the page clock; 1-6 page bit 1 ripples from it
  wire r11 = 1'b1;
  sn7474_sync E42 (.CLK(CLK),
    .D1(pg1_n), .CLK1(pg0_n),   .PRE1_N(r11), .CLR1_N(RUT1_BINIT_L),
    .D2(pg0_n), .CLK2(e42_clk), .PRE2_N(r11), .CLR2_N(RUT1_BINIT_L),
    .Q1(pg1),   .Q1_N(pg1_n),   .Q2(pg0),     .Q2_N(pg0_n)
  );

endmodule
