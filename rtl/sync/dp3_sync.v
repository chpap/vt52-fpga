// dp3_sync.v -- VT52 DATA PATHS, MEMORY AND DECODERS board 5411745, sheet 4 of 5 ("DP3").
//
// Structural netlist traced from drawing MP00035 page 16 (D-CS-5411745-0-1
// rev J). ICs are instances named by E-number; nets carry the schematic names.
// Edge connector pins (J1, J2, J3, J5, J6) and cross-sheet signals are ports.
//
// Contents of the sheet:
//   E30, E37  74193 AC register (AC0-3, AC4-6): count up IA, down DA, load
//             from DO at M2AC, clear ZA. E37 also counts down on ZCAV
//             (E24: the VT52's "AC -= 020" when the line is cleared)
//   E27, E34  74193 X register (X0-3, X4-6): IX / AUTO INC X, DX, M2X, ZX
//   E25 (2)   X8 flip-flop, toggled by DP2-CX8, cleared by ZX; E28 section 3
//             gives DP3-X3 = X3 xor X8 (R19)
//   E31       74193 Y register, loaded from the B bus at B2Y; E25 (1) is the
//             fifth Y stage (VT52), loaded from B4 through E23 / E32
//   W1-W10    12/24-line jumpers (parameter LINES24): with 24 lines Y bit 0
//             (E31 QA) picks the RAM page and Y bits 1-4 go out as DP3-Y0..Y3
//   E29, E36  7485 magnitude comparators, AC vs. DO (the memory buffer):
//             DP3-AC<RAM and DP3-AC=RAM
//   E35, E28  8242 equality comparators, AC vs. DP3-X0..X6, wired AND (R16)
//             -> DP3-CURSOR H; E12-8 gives ADX = ~CURSOR H
//   E14       DP3-TAB = ~(AC0 & AC1 & AC2)
//   E2, E3    7495 video shift register: CD0-CD6 from the character generator,
//             loaded with VSR LD H, shifted by B OSC A; cursor bit shifted in
//             behind CD0 (E15); output E18 -> VID Z H
//
// Gates of E12, E14, E15, E18, E24 and E32 drawn on DP1/DP2 have their inputs
// tied high (E32: low) here.
//
// Reads that rest on the function rather than a clean scan line:
//   - E29 B inputs = DO0..DO3 (the drawing has them under the bus)
//   - E36 A3 (pin 15) tied to ground like B3 (pin 1)
//   - E37 / E34 D3 grounded; their Q3 is not used

// Synchronous twin of rtl/boards/dp3.v, for FPGAs: the 74193s, 7474 and
// 7495s are the rtl/sync twins on the common clock CLK (2 x dot clock). The
// 8242 open-collector comparators are written as logic (wired AND).

`timescale 1ns/1ps

module dp3_sync #(
  parameter LINES24 = 1                 // 1 = W6-W10 in (VT52), 0 = W1-W5 (12 lines)
) (
  input  wire CLK,                      // common system clock (2x dot clock)
  // from DP2
  input  wire DACH, IACH, M2AC_L, ZACH,
  input  wire DXH, IXH, M2X_L, ZXH,
  input  wire DP2_CX8,
  input  wire DYH, DP2_IYH, DP2_B2Y_L, ZYH,
  input  wire ZCAV,                     // J1-7
  // J2: buses
  input  wire [6:0] DO,                 // memory buffer (DP1)
  input  wire [4:0] B,                  // B register (RUT2)
  output wire [6:0] AC,                 // J2-19..40, J5, J6
  // from RUT1 / DP1 (video)
  input  wire VSR_LD_H,                 // J1-13
  input  wire B_OSC_A,                  // J1-22
  input  wire CURSOR_LD_H,              // J1-3
  input  wire DP1_B_CURSOR_H,
  input  wire [6:0] CD,                 // J3 / J5: character generator dots
  output wire VID_Z_H,                  // J1-20, 21; J8-7
  // to DP1
  output wire DP3_PAGE1_SEL_L,
  output wire DP3_PAGE2_SEL_L,
  output wire [6:0] DP3_X,
  output wire [3:0] DP3_Y,
  output wire DP3_CURSOR_H,             // R16 wired AND
  // to DP2
  output wire DP3_AC_LT_RAM,
  output wire DP3_AC_EQ_RAM,
  output wire DP3_ADX,
  output wire DP3_TAB,
  // test points: X and Y registers
  output wire [6:0] X,
  output wire [4:0] Y,
  output wire X8
);

  wire HI = 1'b1;
  wire LO = 1'b0;

  // ---------------------------------------------------------------- pull-ups
  wire r3  = 1'b1;                      // R3: X8 FF preset
  wire r17 = 1'b1;                      // R17: E29 A=B cascade in
  wire r20 = 1'b1;                      // R20: E3 D input
  wire x3_r19;                          // R19: E28 section 3 output

  // ---------------------------------------------------------------- nets
  wire e30_co, e30_bo, e37_co, e37_bo, nc_e37_qd;
  wire e27_co, e27_bo, e34_co, e34_bo, nc_e34_qd;
  wire e31_co, e31_bo;
  wire e24_6, e24_8;
  wire e23_8, e23_6, e23_3;
  wire e32_8;
  wire x8_n, y4, y4_n;
  wire [3:0] yq;                        // E31 QA..QD
  wire e29_gt, e29_eq, e29_lt, nc_e36_gt;
  wire e15_3, e18_11, e2_qd, e3_qd;
  wire [2:0] nc_e2, nc_e3;

  // ---------------------------------------------------------------- AC register
  sn74193_sync E30 (
    .CLK(CLK),
    .UP(IACH), .DOWN(DACH), .LOAD_N(M2AC_L), .CLR(ZACH),
    .A(DO[0]), .B(DO[1]), .C(DO[2]), .D(DO[3]),
    .QA(AC[0]), .QB(AC[1]), .QC(AC[2]), .QD(AC[3]), .CO_N(e30_co), .BO_N(e30_bo)
  );
  sn74193_sync E37 (
    .CLK(CLK),
    .UP(e30_co), .DOWN(e24_6), .LOAD_N(M2AC_L), .CLR(ZACH),
    .A(DO[4]), .B(DO[5]), .C(DO[6]), .D(LO),
    .QA(AC[4]), .QB(AC[5]), .QC(AC[6]), .QD(nc_e37_qd), .CO_N(e37_co), .BO_N(e37_bo)
  );

  // ---------------------------------------------------------------- X register
  sn74193_sync E27 (
    .CLK(CLK),
    .UP(IXH), .DOWN(DXH), .LOAD_N(M2X_L), .CLR(ZXH),
    .A(DO[0]), .B(DO[1]), .C(DO[2]), .D(DO[3]),
    .QA(X[0]), .QB(X[1]), .QC(X[2]), .QD(X[3]), .CO_N(e27_co), .BO_N(e27_bo)
  );
  sn74193_sync E34 (
    .CLK(CLK),
    .UP(e27_co), .DOWN(e27_bo), .LOAD_N(M2X_L), .CLR(ZXH),
    .A(DO[4]), .B(DO[5]), .C(DO[6]), .D(LO),
    .QA(X[4]), .QB(X[5]), .QC(X[6]), .QD(nc_e34_qd), .CO_N(e34_co), .BO_N(e34_bo)
  );

  // ---------------------------------------------------------------- Y register
  sn74193_sync E31 (
    .CLK(CLK),
    .UP(DP2_IYH), .DOWN(DYH), .LOAD_N(DP2_B2Y_L), .CLR(ZYH),
    .A(B[0]), .B(B[1]), .C(B[2]), .D(B[3]),
    .QA(yq[0]), .QB(yq[1]), .QC(yq[2]), .QD(yq[3]), .CO_N(e31_co), .BO_N(e31_bo)
  );

  // ---------------------------------------------------------------- E24 74H11 (gates 2, 3)
  wire nc_e24_12;
  sn74h11 E24 (
    .A1(HI),     .B1(HI),     .C1(HI),     .Y1(nc_e24_12),  // DP2 (D buffer)
    .A2(ZCAV),   .B2(e30_bo), .C2(e30_bo), .Y2(e24_6),      // 5,4,3->6  E37 down
    .A3(e31_co), .B3(e31_bo), .C3(e31_bo), .Y3(e24_8)       // 9,10,11->8 Y4 clock
  );

  // ---------------------------------------------------------------- E23 7400
  sn7400 E23 (
    .A1(DP2_B2Y_L), .B1(DP2_B2Y_L), .Y1(e23_3),             // 1,2->3   B2Y
    .A2(B[4]),      .B2(e23_3),     .Y2(e23_6),             // 4,5->6   preset Y4
    .A3(ZXH),       .B3(ZXH),       .Y3(e23_8),             // 9,10->8  clear X8
    .A4(DP3_PAGE1_SEL_L), .B4(DP3_PAGE1_SEL_L), .Y4(DP3_PAGE2_SEL_L)  // 12,13->11
  );

  // ---------------------------------------------------------------- E32 74H50 section 1
  wire nc_e32_6;
  sn74h50 E32 (
    .A1(e23_6), .B1(e23_3), .C1(ZYH), .D1(ZYH), .X1(LO), .Y1(e32_8),  // clear Y4
    .A2(LO), .B2(LO), .C2(LO), .D2(LO), .Y2(nc_e32_6)                 // DP1
  );

  // ---------------------------------------------------------------- E25 7474
  // half 1: Y bit 4 (toggle on E31 carry / borrow); half 2: X8 (toggle on CX8)
  wire x8_q;
  sn7474_sync E25 (
    .CLK(CLK),
    .D1(y4_n), .CLK1(e24_8),   .PRE1_N(e23_6), .CLR1_N(e32_8),
    .D2(x8_n), .CLK2(DP2_CX8), .PRE2_N(r3),    .CLR2_N(e23_8),
    .Q1(y4), .Q1_N(y4_n), .Q2(x8_q), .Q2_N(x8_n)
  );
  assign X8 = x8_q;
  assign Y  = {y4, yq};

  // ---------------------------------------------------------------- 12/24-line jumpers
  generate if (LINES24) begin : lines24              // W6-W10
    assign DP3_Y = {y4, yq[3:1]};
    assign DP3_PAGE1_SEL_L = yq[0];
  end else begin : lines12                           // W1-W5
    assign DP3_Y = yq;
    assign DP3_PAGE1_SEL_L = LO;
  end endgenerate

  // ---------------------------------------------------------------- 8242 comparators
  // E28 pins 8,9->10: DP3-X3 = ~(X8 L ^ X3) = X3 ^ X8 (R19)
  assign DP3_X = {X[6:4], x3_r19, X[2:0]};
  // E35: AC6/X6, AC5/X5, AC4/X4, AC2/X2; E28: AC0/X0, AC3/X3, AC1/X1 -> R16
  assign DP3_CURSOR_H = (AC[6] ~^ DP3_X[6]) & (AC[5] ~^ DP3_X[5]) & (AC[4] ~^ DP3_X[4]) &
                        (AC[3] ~^ DP3_X[3]) & (AC[2] ~^ DP3_X[2]) & (AC[1] ~^ DP3_X[1]) &
                        (AC[0] ~^ DP3_X[0]);
  assign x3_r19 = x8_n ~^ X[3];                      // E28 8,9->10

  // ---------------------------------------------------------------- 7485 comparators
  sn7485 E29 (
    .A(AC[3:0]), .B(DO[3:0]), .IAGTB(LO), .IAEQB(r17), .IALTB(LO),
    .AGTB(e29_gt), .AEQB(e29_eq), .ALTB(e29_lt)
  );
  sn7485 E36 (
    .A({LO, AC[6:4]}), .B({LO, DO[6:4]}), .IAGTB(e29_gt), .IAEQB(e29_eq), .IALTB(e29_lt),
    .AGTB(nc_e36_gt), .AEQB(DP3_AC_EQ_RAM), .ALTB(DP3_AC_LT_RAM)
  );

  // ---------------------------------------------------------------- E14 74H10 (gate 1)
  wire nc_e14_6, nc_e14_8;
  sn74h10 E14 (
    .A1(AC[2]), .B1(AC[1]), .C1(AC[0]), .Y1(DP3_TAB),       // 13,2,1->12
    .A2(HI), .B2(HI), .C2(HI), .Y2(nc_e14_6),               // DP2
    .A3(HI), .B3(HI), .C3(HI), .Y3(nc_e14_8)                // DP2
  );

  // ---------------------------------------------------------------- E12 7400 (gate 3)
  wire nc_e12_3, nc_e12_6, nc_e12_11;
  sn7400 E12 (
    .A1(HI), .B1(HI), .Y1(nc_e12_3),                        // DP2
    .A2(HI), .B2(HI), .Y2(nc_e12_6),                        // DP2
    .A3(DP3_CURSOR_H), .B3(DP3_CURSOR_H), .Y3(DP3_ADX),     // 9,10->8
    .A4(HI), .B4(HI), .Y4(nc_e12_11)                        // DP2
  );

  // ---------------------------------------------------------------- E15, E18 7400 (DP3 gates)
  wire nc_e15_6, nc_e15_8, nc_e15_11, nc_e18_3, nc_e18_6;
  sn7400 E15 (
    .A1(CURSOR_LD_H), .B1(DP1_B_CURSOR_H), .Y1(e15_3),      // 1,2->3 cursor into the VSR
    .A2(HI), .B2(HI), .Y2(nc_e15_6),                        // DP2
    .A3(HI), .B3(HI), .Y3(nc_e15_8),                        // DP2
    .A4(HI), .B4(HI), .Y4(nc_e15_11)                        // DP2
  );
  sn7400 E18 (
    .A1(HI), .B1(HI), .Y1(nc_e18_3),                        // DP2
    .A2(HI), .B2(HI), .Y2(nc_e18_6),                        // DP2
    .A3(e3_qd), .B3(e3_qd), .Y3(VID_Z_H),                   // 9,10->8
    .A4(B_OSC_A), .B4(B_OSC_A), .Y4(e18_11)                 // 12,13->11 VSR clock
  );

  // ---------------------------------------------------------------- video shift register
  // Shifts QA -> QD; out first: R20 (1), CD6, CD5, CD4, CD3, CD2, CD1, CD0, cursor.
  sn7495_sync E2 (
    .CLK(CLK),
    .SER(e15_3), .A(CD[0]), .B(CD[1]), .C(CD[2]), .D(CD[3]),
    .MODE(VSR_LD_H), .CLK1_N(e18_11), .CLK2_N(e18_11),
    .QA(nc_e2[0]), .QB(nc_e2[1]), .QC(nc_e2[2]), .QD(e2_qd)
  );
  sn7495_sync E3 (
    .CLK(CLK),
    .SER(e2_qd), .A(CD[4]), .B(CD[5]), .C(CD[6]), .D(r20),
    .MODE(VSR_LD_H), .CLK1_N(e18_11), .CLK2_N(e18_11),
    .QA(nc_e3[0]), .QB(nc_e3[1]), .QC(nc_e3[2]), .QD(e3_qd)
  );

endmodule
