// vt52_sync.v -- VT52 top level, synchronous version for FPGAs.
//
// Same as vt52.v, built from the *_sync sheets: every chip runs on one system
// clock CLK = 2 x the dot clock (27.648 MHz), and the E1 dot clock OSC is made
// here by halving CLK. CTRL KEY L is an input (no bidirectional pins).
//
// It holds the ROM, UART & TIMING board (5411743), sheets rut1, rut2 and
// rut3, the DATA PATHS board (5411745), sheets DP1, DP2 and DP3, and the
// character generator board (5411815), wired
// as in vt52.v (see there for the sheet-to-sheet nets). AC is driven by DP3;
// CTRL KEY L is an input.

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
  parameter KB      = 1,         // 1 = keyboard sheet kb_sync (PS/2), 0 = KEY_UP_H / BRK_KEY_L ports
  parameter BRAM    = 0          // 1 = small FPGAs: microcode and character ROMs read through a
                                 //     register (block RAM, one CLK latency), 2102s packed per page
) (
  // ---- system clock, 2 x 13.824 MHz
  input  wire CLK,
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
  output wire BELL_L,           // bell coil driver (low = on)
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
  input  wire CTRL_KEY_L,       // J5-1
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
  // E1 stand-in: dot clock = CLK / 2
  reg OSC = 1'b0;
  always @(posedge CLK) OSC <= ~OSC;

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
  rut1_sync #(.W7(W7), .W8(W8), .W9(W9), .W10(W10), .W11(W11), .POR_CYC(POR_CYC)) RUT1_S (
    .CLK(CLK),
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
  wire key_up_h, brk_key_l;

  // ---------------------------------------------------------------- RUT2: UART, DI mux
  rut2_sync #(.S1(S1), .S2(S2), .S3(S3), .S4(S4),
         .W2(W2), .W3(W3), .W4(W4), .W5(W5), .W6(W6)) RUT2_S (
    .CLK(CLK),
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
  rut3_sync #(.W1(W1), .W12(W12), .ROM_E29(ROM_E29), .ROM_E26(ROM_E26),
         .ROM_E37(ROM_E37), .ROM_E21(ROM_E21), .ROM_REG(BRAM)) RUT3_S (
    .CLK(CLK),
    .RUT1_TE(TE), .RUT1_TW(TW), .RUT1_TH(TH), .RUT1_TJ(TJ),
    .RUT1_INIT_L(INIT_L), .RUT1_BINIT_L(binit_l),
    .FLAG_L(FLAG_L), .IROM(irom),
    .A(A), .D(D), .E(E), .F(F), .G(G), .H(H), .BB(BB), .BC(BC),
    .RUT3_B(rut3_b), .RUT3_C(rut3_c),
    .PC(PC), .LD_PC_L(LD_PC_L), .PC_CLK_L(PC_CLK_L)
  );

  // ---------------------------------------------------------------- DP1: screen RAM, memory buffer
  dp1_sync #(.PAGE2(PAGE2), .RAM_PACK(BRAM)) DP1 (
    .CLK(CLK),
    .DP3_PAGE1_SEL_L(dp3_page1_sel_l), .DP3_PAGE2_SEL_L(dp3_page2_sel_l),
    .DP3_X(dp3_x), .DP3_Y(dp3_y), .DP3_CURSOR_H(DP3_CURSOR_H),
    .DP2_LD_RAM_L(DP2_LD_RAM_L), .T2H(T2H), .DI(DI),
    .DO(DO), .DP1_B_CURSOR_H(DP1_B_CURSOR_H),
    .DP1_A0(), .DP1_A1(), .DP1_A4(), .DP1_A5()
  );

  // ---------------------------------------------------------------- DP2: instruction decoder
  dp2_sync #(.K1(K1)) DP2 (
    .CLK(CLK),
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
  dp3_sync #(.LINES24(LINES24)) DP3 (
    .CLK(CLK),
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
  generate if (KB) begin : kbd
    wire kb_key_up, kb_brk_l;
    kb_sync KB0 (.CLK(CLK), .AC({1'b0, AC}), .KEY_UP_H(kb_key_up), .LD_LED_FLAGS(kb_brk_l),
                 .CAPS_LOCK_L(), .PS2_CLK(PS2_CLK), .PS2_DATA(PS2_DATA));
    assign key_up_h  = kb_key_up;
    assign brk_key_l = BRK_KEY_L & kb_brk_l;
  end else begin : nokbd
    assign key_up_h  = KEY_UP_H;
    assign brk_key_l = BRK_KEY_L;
  end endgenerate

  chargen_sync #(.ROM_E1(ROM_CG), .REG_READ(BRAM)) CG (.CLK(CLK), .AC(AC[2:0]), .DO(DO), .CD(CD));

endmodule
