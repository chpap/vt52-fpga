// vt52_sync.v -- VT52 top level, synchronous version for FPGAs.
//
// Same as vt52.v, built from the *_sync sheets: every chip runs on one system
// clock CLK = 2 x the dot clock (27.648 MHz), and the E1 dot clock OSC is made
// here by halving CLK. AC and CTRL KEY L are inputs (no bidirectional pins).
//
// So far this holds the ROM, UART & TIMING board (5411743): its three logic
// sheets rut1, rut2 and rut3, wired to each
// other by their cross-sheet signals (RUT1-xx, RUT3-xx). Signals that leave
// the board on J1..J6 are the ports of this module, named as on the drawings,
// until the DP board, keyboard and character generator are added here.
//
// Sheet-to-sheet nets:
//   RUT1 -> RUT2: INIT H, CFF L, baud clocks 9600..75 and 110
//   RUT1 -> RUT3: TE, TW, TH, TJ, INIT L, B INIT L
//   RUT3 -> RUT2: RUT3-B, RUT3-C, and ROM bits D..H (also on J2) into the DI mux
//   RUT1 -> DP1:  T2H (J1-9), loads the memory buffer
//   RUT2 -> DP1:  DI0..DI6 (J2), RAM data in
//   DP1 -> RUT2:  DO0..DO6 (J2), memory buffer, also to J6/J7
//
// Switch and jumper settings are passed down as parameters (see each sheet).

`timescale 1ns/1ps

module vt52_sync #(
  // RUT1
  parameter W7  = 0,           // 0 = 60 Hz, 1 = 50 Hz
  parameter W8  = 1, parameter W9 = 0, parameter W10 = 0, parameter W11 = 1,
  parameter POR_CYC = 64,
  // RUT2
  parameter S1 = 1, parameter S2 = 4, parameter S3 = 1, parameter S4 = 0,
  parameter W2 = 0, parameter W3 = 1, parameter W4 = 1, parameter W5 = 0, parameter W6 = 0,
  // RUT3
  parameter W1 = 0, parameter W12 = 1,
  // DP1
  parameter PAGE2 = 1,         // 0 = VT51 (no page 2 RAM)
  parameter ROM_E29 = "../roms/23-124a9.hex",
  parameter ROM_E26 = "../roms/23-125a9.hex",
  parameter ROM_E37 = "../roms/23-126a9.hex",
  parameter ROM_E21 = "../roms/23-127a9.hex"
) (
  // ---- system clock, 2 x 13.824 MHz
  input  wire CLK,
  // ---- J3
  input  wire DIS_OSC_L,        // J3-9
  input  wire EXT_H,            // J3-11
  input  wire R_INIT_H,         // J3-10
  // ---- J1 / J6: video and timing, to the DP board
  input  wire SVID,             // J1-5
  input  wire ZCAV,             // J1-7
  input  wire SCFF,             // J1-6
  input  wire MODE1_L,          // J1-8
  output wire B_OSC_A,          // J1-22
  output wire TE, TF, TW, TG, TH, TJ, T2H,
  output wire EN_CYCLE_L,       // J6-3
  output wire HORIZ_L,          // J1-1
  output wire SYNC_L,           // J1-2
  output wire H_FLY_H,          // J6-2
  output wire VERT_H,           // J2-50
  output wire TSC_L,            // J2-52
  output wire AUTO_INC_X_H,     // J1-4
  output wire VSR_LD_H,         // J1-13
  output wire CURSOR_LD_H,      // J1-3
  output wire HZ60_J,           // J1-14
  output wire INIT_L,           // J6-4
  // ---- J2: DP board
  input  wire M2B, M2U, RUFL,
  input  wire MUX_A, MUX_B,
  input  wire [6:0] AC,
  input  wire FLAG_L,           // J2-53
  input  wire IROM,             // J2-51
  output wire [6:0] DI,         // also DP1 RAM data in
  output wire [6:0] DO,         // DP1 memory buffer (J2, J6, J7)
  output wire DP1_B_CURSOR_H,
  // ---- DP2 / DP3 signals into DP1 (until those sheets exist)
  input  wire DP2_LD_RAM_L,
  input  wire DP3_PAGE1_SEL_L, DP3_PAGE2_SEL_L,
  input  wire [6:0] DP3_X,
  input  wire [3:0] DP3_Y,
  input  wire DP3_CURSOR_H,
  output wire [4:0] B,
  output wire UR, UT, EOC,
  output wire KEY_CLICK_L,      // J2-2
  output wire A, D, E, F, G, H, // J2-47, 25, 28, 33, 36, 41: ROM bits 7, 4..0
  output wire BB, BC,           // J2-48, 49
  // ---- J4: serial line
  input  wire REC_DATA_H,       // J4-5
  output wire TRANS_DATA_L,     // J4-7
  // ---- J5: keyboard
  input  wire CTRL_KEY_L,       // J5-1
  input  wire BRK_KEY_L,        // J5-2
  // ---- test points
  output wire [9:0] PC,
  output wire LD_PC_L,
  output wire PC_CLK_L
);

  // ---------------------------------------------------------------- cross-sheet nets
  // E1 stand-in: dot clock = CLK / 2
  reg OSC = 1'b0;
  always @(posedge CLK) OSC <= ~OSC;

  wire init_h, binit_l, cff_l;
  wire b9600, b4800, b2400, b1200, b600, b300, b150, b110, b75;
  wire rut3_b, rut3_c;

  // ---------------------------------------------------------------- RUT1: timing
  rut1_sync #(.W7(W7), .W8(W8), .W9(W9), .W10(W10), .W11(W11), .POR_CYC(POR_CYC)) RUT1_S (
    .CLK(CLK),
    .OSC(OSC), .DIS_OSC_L(DIS_OSC_L), .EXT_H(EXT_H), .R_INIT_H(R_INIT_H),
    .SVID(SVID), .ZCAV(ZCAV), .SCFF(SCFF),
    .B_OSC_A(B_OSC_A),
    .TE(TE), .TF(TF), .TW(TW), .TG(TG), .TH(TH), .TJ(TJ), .T2H(T2H),
    .EN_CYCLE_L(EN_CYCLE_L),
    .HORIZ_L(HORIZ_L), .SYNC_L(SYNC_L), .H_FLY_H(H_FLY_H), .VERT_H(VERT_H),
    .TSC_L(TSC_L), .AUTO_INC_X_H(AUTO_INC_X_H), .VSR_LD_H(VSR_LD_H),
    .CURSOR_LD_H(CURSOR_LD_H), .CFF_L(cff_l), .HZ60_J(HZ60_J),
    .B9600(b9600), .B4800(b4800), .B2400(b2400), .B1200(b1200), .B600(b600),
    .B300(b300), .B150(b150), .B110(b110), .B75(b75),
    .INIT_H(init_h), .INIT_L(INIT_L), .BINIT_L(binit_l)
  );

  // ---------------------------------------------------------------- RUT2: UART, DI mux
  rut2_sync #(.S1(S1), .S2(S2), .S3(S3), .S4(S4),
         .W2(W2), .W3(W3), .W4(W4), .W5(W5), .W6(W6)) RUT2_S (
    .CLK(CLK),
    .RUT1_INIT_H(init_h), .RUT1_CFF_L(cff_l),
    .B9600(b9600), .B4800(b4800), .B2400(b2400), .B1200(b1200), .B600(b600),
    .B300(b300), .B150(b150), .B110(b110), .B75(b75),
    .RUT3_B(rut3_b), .RUT3_C(rut3_c),
    .MODE1_L(MODE1_L),
    .DO(DO), .M2B(M2B), .M2U(M2U), .RUFL(RUFL), .MUX_A(MUX_A), .MUX_B(MUX_B),
    .DSEL({D, E, F, G, H}), .AC(AC),
    .DI(DI), .B(B), .UR(UR), .UT(UT), .EOC(EOC), .KEY_CLICK_L(KEY_CLICK_L),
    .REC_DATA_H(REC_DATA_H), .TRANS_DATA_L(TRANS_DATA_L),
    .CTRL_KEY_L(CTRL_KEY_L), .BRK_KEY_L(BRK_KEY_L)
  );

  // ---------------------------------------------------------------- RUT3: ROM and PC
  rut3_sync #(.W1(W1), .W12(W12), .ROM_E29(ROM_E29), .ROM_E26(ROM_E26),
         .ROM_E37(ROM_E37), .ROM_E21(ROM_E21)) RUT3_S (
    .CLK(CLK),
    .RUT1_TE(TE), .RUT1_TW(TW), .RUT1_TH(TH), .RUT1_TJ(TJ),
    .RUT1_INIT_L(INIT_L), .RUT1_BINIT_L(binit_l),
    .FLAG_L(FLAG_L), .IROM(IROM),
    .A(A), .D(D), .E(E), .F(F), .G(G), .H(H), .BB(BB), .BC(BC),
    .RUT3_B(rut3_b), .RUT3_C(rut3_c),
    .PC(PC), .LD_PC_L(LD_PC_L), .PC_CLK_L(PC_CLK_L)
  );

  // ---------------------------------------------------------------- DP1: screen RAM, memory buffer
  dp1_sync #(.PAGE2(PAGE2)) DP1 (
    .CLK(CLK),
    .DP3_PAGE1_SEL_L(DP3_PAGE1_SEL_L), .DP3_PAGE2_SEL_L(DP3_PAGE2_SEL_L),
    .DP3_X(DP3_X), .DP3_Y(DP3_Y), .DP3_CURSOR_H(DP3_CURSOR_H),
    .DP2_LD_RAM_L(DP2_LD_RAM_L), .T2H(T2H), .DI(DI),
    .DO(DO), .DP1_B_CURSOR_H(DP1_B_CURSOR_H),
    .DP1_A0(), .DP1_A1(), .DP1_A4(), .DP1_A5()
  );

endmodule
