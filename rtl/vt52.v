// vt52.v -- VT52 top level.
//
// This holds the ROM, UART & TIMING board (5411743), sheets rut1, rut2 and
// rut3, and the DATA PATHS board (5411745), sheets DP1, DP2 and DP3, wired to
// each other by their cross-sheet and connector signals. The remaining signals
// are the ports of this module, named as on the drawings: the connectors to
// the keyboard, character generator, serial line, printer port and monitor.
//
// Sheet-to-sheet nets:
//   RUT1 -> RUT2: INIT H, CFF L, baud clocks 9600..75 and 110
//   RUT1 -> RUT3: TE, TW, TH, TJ, INIT L, B INIT L
//   RUT3 -> RUT2: RUT3-B, RUT3-C, and ROM bits D..H (also on J2) into the DI mux
//   RUT1 -> DP1:  T2H (J1-9), loads the memory buffer
//   RUT2 -> DP1:  DI0..DI6 (J2), RAM data in
//   DP1 -> RUT2:  DO0..DO6 (J2), memory buffer, also to J6/J7
//   DP2 -> RUT1:  SCFF, SVID, ZCAV (J1)
//   DP2 -> RUT2:  MODE1 L, M2B, M2U L, RUF L, MUX A, MUX B
//   DP2 -> RUT3:  FLAG L, IROM
//   DP2 -> DP1:   LD RAM L;  DP2 -> DP3: AC / X / Y count, load and clear
//   DP3 -> DP1:   X0..X6, Y0..Y3, PAGE 1/2 SEL L, CURSOR H
//   DP3 -> RUT2:  AC0..AC6;  RUT2 -> DP3: B0..B4
//   DP3 -> DP2:   AC<RAM, AC=RAM, ADX, TAB
//   DP1, DP3 -> CHARGEN: DO0..DO6, AC0..AC2;  CHARGEN -> DP3: CD0..CD6
//
// Switch and jumper settings are passed down as parameters (see each sheet).
// The character generator board (5411815, chargen.v) is wired in too.
// The E1 13.824 MHz crystal oscillator is outside, on the OSC input, so that a
// simulation can use the osc model and an FPGA can feed it from a PLL.

`timescale 1ns/1ps

module vt52 #(
  // RUT1
  parameter W7  = 0,           // 0 = 60 Hz, 1 = 50 Hz
  parameter W8  = 1, parameter W9 = 0, parameter W10 = 0, parameter W11 = 1,
  parameter POR_NS = 2000,
  // RUT2
  parameter S1 = 1, parameter S2 = 4, parameter S3 = 1, parameter S4 = 0,
  parameter W2 = 0, parameter W3 = 1, parameter W4 = 1, parameter W5 = 0, parameter W6 = 0,
  // RUT3
  parameter W1 = 0, parameter W12 = 1,
  // DP1 / DP2 / DP3
  parameter PAGE2 = 1,         // 0 = VT51 (no page 2 RAM)
  parameter K1 = 0,            // 1 = bell switch K1 closed
  parameter LINES24 = 1,       // 1 = 24 lines (W6-W10), 0 = 12 lines (W1-W5)
  parameter ROM_E29 = "../roms/23-124a9.hex",
  parameter ROM_E26 = "../roms/23-125a9.hex",
  parameter ROM_E37 = "../roms/23-126a9.hex",
  parameter ROM_E21 = "../roms/23-127a9.hex",
  // character generator
  parameter ROM_CG  = "../roms/23-002b4.hex",
  parameter KB      = 1          // 1 = keyboard sheet kb (PS/2), 0 = KEY_UP_H / BRK_KEY_L ports
) (
  // ---- E1 oscillator output (13.824 MHz)
  input  wire OSC,
  // ---- J3
  input  wire DIS_OSC_L,        // J3-9
  input  wire EXT_H,            // J3-11
  input  wire R_INIT_H,         // J3-10
  // ---- J1 / J6: video and timing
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
  output wire VID_Z_H,          // J1-20, 21: video out (DP3)
  // ---- character generator board (J3/J5 of DP3), brought out for test
  output wire [6:0] CD,         // CD0..CD6 dots (low = lit)
  // ---- jump condition inputs (DP2)
  input  wire CSF_L,            // PSCJ
  input  wire CCF_L,            // PRQJ
  input  wire COP_L,            // COPJ (pull-up on DP2)
  input  wire KEY_UP_H,         // KEYJ (keyboard, addressed by AC); used when KB = 0
  // ---- printer port, bell
  output wire C_LD_L,           // J3-9
  output wire CEN_L,            // J3-10, J4-3
  output wire GRAPHIC_L,        // J4-7
  output tri  BELL_L,           // bell coil driver (open collector)
  // ---- internal buses, brought out for test
  output wire [6:0] AC,         // AC0..AC6 (also J5-3..8 to the keyboard)
  output wire [6:0] DI,
  output wire [6:0] DO,
  output wire [4:0] B,
  output wire [6:0] X,          // X register
  output wire [4:0] Y,          // Y register (bit 0 = page on the VT52)
  output wire X8,
  output wire MODE1_L,
  output wire FLAG_L,
  output wire DP2_LD_RAM_L,
  output wire DP3_CURSOR_H,
  output wire DP1_B_CURSOR_H,
  output wire UR, UT, EOC,
  output wire KEY_CLICK_L,      // J2-2
  output wire A, D, E, F, G, H, // ROM bits 7, 4..0
  output wire BB, BC,           // ROM bits 6, 5
  // ---- J4: serial line
  input  wire REC_DATA_H,       // J4-5
  output wire TRANS_DATA_L,     // J4-7
  input  wire OFF_LINE_L,       // not on the board: low = off-line, in parallel with S1 position 1
  // ---- J5: keyboard
  inout  wire CTRL_KEY_L,       // J5-1
  input  wire BRK_KEY_L,        // J5-2 (with KB = 1, ANDed with the keyboard's BREAK)
  // ---- PS/2 keyboard (KB = 1)
  inout  wire PS2_CLK,
  inout  wire PS2_DATA,
  // ---- test points
  output wire [9:0] PC,
  output wire LD_PC_L,
  output wire PC_CLK_L
);

  // ---------------------------------------------------------------- cross-sheet nets
  wire init_h, binit_l, cff_l;
  wire b9600, b4800, b2400, b1200, b600, b300, b150, b110, b75;
  wire rut3_b, rut3_c;
  wire svid, zcav, scff, m2b_l, m2u_l, ruf_l, mux_a, mux_b, irom;
  wire dp3_page1_sel_l, dp3_page2_sel_l;
  wire [6:0] dp3_x;
  wire [3:0] dp3_y;
  wire dach, iach, m2ac_l, zach, dxh, ixh, m2x_l, zxh, cx8, dyh, iyh, b2y_l, zyh;
  wire ac_lt_ram, ac_eq_ram, adx, tab;

  // ---------------------------------------------------------------- RUT1: timing
  rut1 #(.W7(W7), .W8(W8), .W9(W9), .W10(W10), .W11(W11), .POR_NS(POR_NS)) RUT1 (
    .OSC(OSC), .DIS_OSC_L(DIS_OSC_L), .EXT_H(EXT_H), .R_INIT_H(R_INIT_H),
    .SVID(svid), .ZCAV(zcav), .SCFF(scff),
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

  // keyboard lines (keyboard sheet below)
  wire key_up_h;
  tri1 brk_key_l;                    // FC1-6 / J5-2, pulled up on RUT2 (R18)

  // ---------------------------------------------------------------- RUT2: UART, DI mux
  rut2 #(.S1(S1), .S2(S2), .S3(S3), .S4(S4),
         .W2(W2), .W3(W3), .W4(W4), .W5(W5), .W6(W6)) RUT2 (
    .RUT1_INIT_H(init_h), .RUT1_CFF_L(cff_l),
    .B9600(b9600), .B4800(b4800), .B2400(b2400), .B1200(b1200), .B600(b600),
    .B300(b300), .B150(b150), .B110(b110), .B75(b75),
    .RUT3_B(rut3_b), .RUT3_C(rut3_c),
    .MODE1_L(MODE1_L),
    .DO(DO), .M2B(m2b_l), .M2U(m2u_l), .RUFL(ruf_l), .MUX_A(mux_a), .MUX_B(mux_b),
    .DSEL({D, E, F, G, H}), .AC(AC),
    .DI(DI), .B(B), .UR(UR), .UT(UT), .EOC(EOC), .KEY_CLICK_L(KEY_CLICK_L),
    .REC_DATA_H(REC_DATA_H), .TRANS_DATA_L(TRANS_DATA_L), .OFF_LINE_L(OFF_LINE_L),
    .CTRL_KEY_L(CTRL_KEY_L), .BRK_KEY_L(brk_key_l)
  );

  // ---------------------------------------------------------------- RUT3: ROM and PC
  rut3 #(.W1(W1), .W12(W12), .ROM_E29(ROM_E29), .ROM_E26(ROM_E26),
         .ROM_E37(ROM_E37), .ROM_E21(ROM_E21)) RUT3 (
    .RUT1_TE(TE), .RUT1_TW(TW), .RUT1_TH(TH), .RUT1_TJ(TJ),
    .RUT1_INIT_L(INIT_L), .RUT1_BINIT_L(binit_l),
    .FLAG_L(FLAG_L), .IROM(irom),
    .A(A), .D(D), .E(E), .F(F), .G(G), .H(H), .BB(BB), .BC(BC),
    .RUT3_B(rut3_b), .RUT3_C(rut3_c),
    .PC(PC), .LD_PC_L(LD_PC_L), .PC_CLK_L(PC_CLK_L)
  );

  // ---------------------------------------------------------------- DP1: screen RAM, memory buffer
  dp1 #(.PAGE2(PAGE2)) DP1 (
    .DP3_PAGE1_SEL_L(dp3_page1_sel_l), .DP3_PAGE2_SEL_L(dp3_page2_sel_l),
    .DP3_X(dp3_x), .DP3_Y(dp3_y), .DP3_CURSOR_H(DP3_CURSOR_H),
    .DP2_LD_RAM_L(DP2_LD_RAM_L), .T2H(T2H), .DI(DI),
    .DO(DO), .DP1_B_CURSOR_H(DP1_B_CURSOR_H),
    .DP1_A0(), .DP1_A1(), .DP1_A4(), .DP1_A5()
  );

  // ---------------------------------------------------------------- DP2: instruction decoder
  dp2 #(.K1(K1)) DP2 (
    .TE(TE), .TF(TF), .TW(TW), .TG(TG), .TH(TH), .AUTO_INC_X_H(AUTO_INC_X_H),
    .A(A), .BB(BB), .BC(BC), .D(D), .E(E), .F(F), .G(G), .H(H),
    .CSF_L(CSF_L), .KEY_CLICK_L(KEY_CLICK_L), .HZ60_J(HZ60_J), .CCF_L(CCF_L),
    .COP_L(COP_L), .EOC(EOC), .UT(UT), .UR(UR), .TSC_L(TSC_L), .SYNC_L(SYNC_L),
    .KEY_UP_H(key_up_h),
    .DP3_AC_LT_RAM(ac_lt_ram), .DP3_AC_EQ_RAM(ac_eq_ram), .DP3_ADX(adx), .DP3_TAB(tab),
    .SCFF(scff), .SVID(svid), .ZCAV(zcav), .MODE1_L(MODE1_L),
    .IROM(irom), .FLAG_L(FLAG_L), .MUX_A(mux_a), .MUX_B(mux_b),
    .M2U_L(m2u_l), .RUF_L(ruf_l), .M2B_L(m2b_l),
    .C_LD_L(C_LD_L), .CEN_L(CEN_L), .GRAPHIC_L(GRAPHIC_L), .BELL_L(BELL_L),
    .DP2_LD_RAM_L(DP2_LD_RAM_L),
    .DACH(dach), .IACH(iach), .M2AC_L(m2ac_l), .ZACH(zach),
    .DXH(dxh), .IXH(ixh), .M2X_L(m2x_l), .ZXH(zxh), .DP2_CX8(cx8),
    .DYH(dyh), .DP2_IYH(iyh), .DP2_B2Y_L(b2y_l), .ZYH(zyh)
  );

  // ---------------------------------------------------------------- DP3: AC, X, Y, compare, video
  dp3 #(.LINES24(LINES24)) DP3 (
    .DACH(dach), .IACH(iach), .M2AC_L(m2ac_l), .ZACH(zach),
    .DXH(dxh), .IXH(ixh), .M2X_L(m2x_l), .ZXH(zxh), .DP2_CX8(cx8),
    .DYH(dyh), .DP2_IYH(iyh), .DP2_B2Y_L(b2y_l), .ZYH(zyh), .ZCAV(zcav),
    .DO(DO), .B(B), .AC(AC),
    .VSR_LD_H(VSR_LD_H), .B_OSC_A(B_OSC_A), .CURSOR_LD_H(CURSOR_LD_H),
    .DP1_B_CURSOR_H(DP1_B_CURSOR_H), .CD(CD), .VID_Z_H(VID_Z_H),
    .DP3_PAGE1_SEL_L(dp3_page1_sel_l), .DP3_PAGE2_SEL_L(dp3_page2_sel_l),
    .DP3_X(dp3_x), .DP3_Y(dp3_y), .DP3_CURSOR_H(DP3_CURSOR_H),
    .DP3_AC_LT_RAM(ac_lt_ram), .DP3_AC_EQ_RAM(ac_eq_ram), .DP3_ADX(adx), .DP3_TAB(tab),
    .X(X), .Y(Y), .X8(X8)
  );

  // ---------------------------------------------------------------- character generator board
  // ---------------------------------------------------------------- keyboard 5411170 (PS/2)
  assign brk_key_l = BRK_KEY_L ? 1'bz : 1'b0;
  generate if (KB) begin : kbd
    kb KB0 (.AC({1'b0, AC}), .KEY_UP_H(key_up_h), .LD_LED_FLAGS(brk_key_l),
            .CAPS_LOCK_L(), .PS2_CLK(PS2_CLK), .PS2_DATA(PS2_DATA));
  end else begin : nokbd
    assign key_up_h = KEY_UP_H;
  end endgenerate

  chargen #(.ROM_E1(ROM_CG)) CG (.AC(AC[2:0]), .DO(DO), .CD(CD));

endmodule
