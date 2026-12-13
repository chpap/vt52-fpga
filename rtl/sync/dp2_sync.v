// dp2_sync.v -- VT52 DATA PATHS, MEMORY AND DECODERS board 5411745, sheet 3 of 5 ("DP2").
//
// Structural netlist traced from drawing MP00035 page 15 (D-CS-5411745-0-1
// rev J). ICs are instances named by E-number; nets carry the schematic names.
// Edge connector pins (J1, J2, J3, J4) and cross-sheet signals are ports.
//
// This sheet is the instruction decoder of the microcoded processor. The ROM
// bits arrive from RUT3 on J2: A = bit 7, BB = bit 6, BC = bit 5, D = bit 4,
// E = bit 3, F = bit 2, G = bit 1, H = bit 0.
//
// Contents of the sheet:
//   E1   7442 TE decoder, strobed by TE & E & ~A (E21):
//          0 ZXZY, 1 X8, 2 IXDY, 3 IX, 4 ZA, 5 M1, 6 ZX, 7 M0
//   E4   7442 TF decoder, strobed by TF & F & ~A (E21):
//          0 DXDY, 1 IA, 2 IA1, 3 IY, 4 DY, 5 IROM, 6 DX, 7 DA
//   E17  7442 TW decoder, strobed by TW & none of A E F G H (E22 wired NOR):
//          0 SCFF, 1 SVID, 2 B2Y, 3 CBFF, 4 ZCAV, 5 C LD (LPB), 6 EN C (EPR),
//          7 HC-ZY (HPR!ZY)
//   E7   74155 G decoder (~A & G): section 1 (D = 1, static) AC2M, U2M, B2M,
//        GRAPHIC; section 2 (D = 0, at TH) M2AC, M2X, M2U, M2B
//   E8   74150 jump condition mux -> FLAG L. Mode 0 (MODE0 L low) selects
//        D0-D7: CSF, TAB, KEY CLICK, 60HJ, CCF, COP, UT&EOC, TSC; mode 1
//        selects D8-D15: UR, AC=RAM (AEMJ), AC<RAM, ADX, AC=RAM, R18 (true),
//        SYNC, KEY UP
//   E5   mode flip-flop (M0 / M1), ZX H and ZY H
//   E19  DONE latch: cleared at TE by an instruction with bit 7 = 0, set by LD RAM
//   E13  write flip-flop (clocked by TW, cleared by TG) -> DP2-LD RAM L; the
//        D input is "bit 7 set, not DONE, and (mode 1 or AC >= RAM)", or a
//        DI mux select (A2M, B2M, U2M); second half: bell toggle (CBFF)
//   E11  MUX A / MUX B, and the M2U flip-flop (set at TH, cleared at TE)
//   E16  RUF L: transparent latch of U2M L, open during TF
//   E18  CEN latch: set by EN C, cleared by HC-ZY
//   E6, E9, E10, E21  count pulses for the AC, X and Y counters on DP3
//
// Gates of E12, E14, E15, E18 and E24 drawn on DP3 have their inputs tied
// high here. E22's G and H inverters are drawn dashed; they are fitted here,
// which gives MAME's (inst & 0217) == 0 test for the TW decoder.
//
// Pull-up resistors are modelled with tri1 nets or constants.
// Reads that rest on the function rather than a clean scan line:
//   - E21 pins 3, 4 (pre-increment of AC at TE) = A and MODE1 L
//   - E13 pin 3 (write flip-flop clock) = TW
//   - E11 pin 1 (M2U flip-flop clear) = TE L (E15-8)
//   - E8 select order: S2 S1 S0 = BB BC D, as MAME's (inst & 0160)

// Synchronous twin of rtl/boards/dp2.v, for FPGAs: the 7474 is the rtl/sync
// twin on the common clock CLK (2 x dot clock). The gate latches (mode, DONE,
// M2U, RUF, CEN) take their feedback from a copy registered on CLK, so there
// is no combinational loop (see rut1_sync). The 7406 open-collector wired NOR
// is written as logic, and BELL L is driven both ways.

`timescale 1ns/1ps

module dp2_sync #(
  parameter K1 = 0                      // 1 = bell switch K1 closed (holds the bell FF clear)
) (
  input  wire CLK,                      // common system clock (2x dot clock)
  // from RUT1 (time states)
  input  wire TE, TF, TW, TG, TH,
  input  wire AUTO_INC_X_H,             // J1-4
  // ROM bits from RUT3 (J2)
  input  wire A, BB, BC, D, E, F, G, H,
  // jump conditions
  input  wire CSF_L,                    // copier / printer flags (PSCJ)
  input  wire KEY_CLICK_L,              // J2-2 (R22 pull-up)
  input  wire HZ60_J,                   // J1-14 (FRQJ)
  input  wire CCF_L,                    // PRQJ
  input  wire COP_L,                    // COPJ (R21 pull-up)
  input  wire EOC, UT, UR,              // J2-7, 5, 4 from the UART
  input  wire TSC_L,                    // J2-52
  input  wire SYNC_L,                   // J1-2
  input  wire KEY_UP_H,                 // keyboard
  // from DP3
  input  wire DP3_AC_LT_RAM,            // DP3-AC<RAM
  input  wire DP3_AC_EQ_RAM,            // DP3-AC=RAM
  input  wire DP3_ADX,                  // AC != X (cursor compare)
  input  wire DP3_TAB,
  // J1: to RUT1
  output wire SCFF,                     // J1-6
  output wire SVID,                     // J1-5
  output wire ZCAV,                     // J1-7, also DP3
  output wire MODE1_L,                  // J1-8
  // J2: to RUT2 / RUT3
  output wire IROM,                     // J2-51
  output wire FLAG_L,                   // J2-53
  output wire MUX_A,                    // J2-43
  output wire MUX_B,                    // J2-44
  output wire M2U_L,                    // J2-6
  output wire RUF_L,                    // J2-3
  output wire M2B_L,                    // J2-18
  // J3 / J4: printer port
  output wire C_LD_L,                   // J3-9 (LPB)
  output wire CEN_L,                    // J3-10, J4-3
  output wire GRAPHIC_L,                // J4-7
  output wire BELL_L,                   // E22-6, bell coil driver (low = on)
  // to DP1
  output wire DP2_LD_RAM_L,
  // to DP3: counter controls
  output wire DACH, IACH, M2AC_L, ZACH, // AC
  output wire DXH, IXH, M2X_L, ZXH,     // X
  output wire DP2_CX8,                  // X8 toggle
  output wire DYH, DP2_IYH, DP2_B2Y_L, ZYH  // Y
);

  wire HI = 1'b1;
  wire LO = 1'b0;

  // ---------------------------------------------------------------- pull-ups
  wire twn;                             // R15 1K: E22 wired NOR of A E F G H
  wire key_click_l = KEY_CLICK_L;       // R22 (inputs are driven on an FPGA)
  wire cop_l       = COP_L;             // R21
  wire r18 = 1'b1;                      // R18: TRUJ input, always true
  wire r7  = 1'b1;                      // R7: bell FF preset
  wire r14 = 1'b1;                      // R14 on the TW net (not modelled)
  wire k1_l = K1 ? 1'b0 : 1'b1;         // R1 pull-up, K1 to ground

  // ---------------------------------------------------------------- nets
  wire x;                               // E20-8: ~A
  wire d_b;                             // E24-12: buffered D
  wire te_l;                            // E15-8
  wire e21_8, e21_12, e21_6, e15_6;     // decoder strobes, AC pre-increment
  wire zxzy_l, ix_l, ixdy_l, za_l, m1_l, zx_l, m0_l;
  wire dxdy_l, ia_l, ia1_l, dy_l, dx_l;
  wire b2y_l, cbff_l, en_c_l, hczy_l;
  wire ac2m_l, u2m_l, b2m_l, m2u_dec_l;
  wire mode0_l;
  wire e9_11, e10_1, e10_4, e10_13;
  wire e19_6, e19_8, e19_11, e19_3, e20_3, e20_6, e20_11;
  wire e14_8, e14_6, e15_11;
  wire e11_6, e12_6, e12_11, e12_3;
  wire e16_11, e16_3, e16_6;
  wire e18_3;
  wire ld_ram_q, bell_q, bell_q_n;

  // gate-latch feedback, registered on CLK
  reg mode0_q = 1'b0, done_q = 1'b1, m2u_q = 1'b1, ruf_q = 1'b1, cen_q = 1'b1;
  always @(posedge CLK) begin
    mode0_q <= mode0_l;
    done_q  <= e19_8;
    m2u_q   <= M2U_L;
    ruf_q   <= RUF_L;
    cen_q   <= CEN_L;
  end
  wire [9:8] nc_e1, nc_e4, nc_e17;

  // ---------------------------------------------------------------- E22 7406
  // 1->2 H, 3->4 E, 9->8 F, 11->10 G, 13->12 A: wired NOR (R15) = twn
  // 5->6: bell FF Q -> bell coil
  assign twn    = ~(H | E | F | G | A);
  assign BELL_L = ~bell_q;

  // ---------------------------------------------------------------- E20 7400
  sn7400 E20 (
    .A1(x),        .B1(G),        .Y1(e20_3),     // 1,2->3   ~A & G (G decoder enable)
    .A2(e20_3),    .B2(e20_3),    .Y2(e20_6),     // 4,5->6
    .A3(A),        .B3(A),        .Y3(x),         // 9,10->8  X = ~A
    .A4(e19_3),    .B4(e10_13),   .Y4(e20_11)     // 12,13->11 write FF D
  );

  // ---------------------------------------------------------------- E24 74H11 (gate 1)
  wire nc_e24_6, nc_e24_8;
  sn74h11 E24 (
    .A1(D),  .B1(D),  .C1(D),  .Y1(d_b),          // 1,2,13->12
    .A2(HI), .B2(HI), .C2(HI), .Y2(nc_e24_6),     // DP3
    .A3(HI), .B3(HI), .C3(HI), .Y3(nc_e24_8)      // DP3
  );

  // ---------------------------------------------------------------- E15 7400
  wire nc_e15_3;
  sn7400 E15 (
    .A1(HI),       .B1(HI),       .Y1(nc_e15_3),  // DP3
    .A2(TW),       .B2(twn),      .Y2(e15_6),     // 4,5->6   TW decoder strobe
    .A3(TE),       .B3(TE),       .Y3(te_l),      // 9,10->8  TE L
    .A4(DP3_AC_LT_RAM), .B4(DP3_AC_LT_RAM), .Y4(e15_11)  // 12,13->11 AC >= RAM
  );

  // ---------------------------------------------------------------- E21 74H10
  sn74h10 E21 (
    .A1(F),  .B1(x),       .C1(TF), .Y1(e21_12),  // 13,2,1->12 TF decoder strobe
    .A2(A),  .B2(MODE1_L), .C2(TE), .Y2(e21_6),   // 3,4,5->6   AC pre-increment (mode 0, bit 7)
    .A3(TE), .B3(E),       .C3(x),  .Y3(e21_8)    // 10,11,9->8 TE decoder strobe
  );

  // ---------------------------------------------------------------- decoders (7442)
  // A (15) = D, B (14) = BC, C (13) = BB, D (12) = strobe
  sn7442 E1 (.A(d_b), .B(BC), .C(BB), .D(e21_8),
             .Y_N({nc_e1, m0_l, zx_l, m1_l, za_l, ix_l, ixdy_l, DP2_CX8, zxzy_l}));
  sn7442 E4 (.A(d_b), .B(BC), .C(BB), .D(e21_12),
             .Y_N({nc_e4, DACH, dx_l, IROM, dy_l, DP2_IYH, ia1_l, ia_l, dxdy_l}));
  sn7442 E17 (.A(d_b), .B(BC), .C(BB), .D(e15_6),
             .Y_N({nc_e17, hczy_l, en_c_l, C_LD_L, ZCAV, cbff_l, b2y_l, SVID, SCFF}));
  assign DP2_B2Y_L = b2y_l;

  // ---------------------------------------------------------------- E7 74155
  // A (13) = BB, B (3) = BC; 1C (1) = 2C (15) = D; 1G (2) = E20-3; 2G (14) = E14-6
  sn74155 E7 (
    .A(BB), .B(BC),
    .C1(d_b), .G1_N(e20_3),
    .C2_N(d_b), .G2_N(e14_6),
    .Y1_N({GRAPHIC_L, b2m_l, u2m_l, ac2m_l}),     // 4, 5, 6, 7
    .Y2_N({M2B_L, m2u_dec_l, M2X_L, M2AC_L})      // 12, 11, 10, 9
  );

  // ---------------------------------------------------------------- E14 74H10
  wire nc_e14_12;
  sn74h10 E14 (
    .A1(HI), .B1(HI),    .C1(HI),    .Y1(nc_e14_12),   // DP3 (TAB)
    .A2(TH), .B2(e20_6), .C2(e20_6), .Y2(e14_6),       // 3,4,5->6  G decoder at TH
    .A3(TG), .B3(TG),    .C3(TG),    .Y3(e14_8)        // 9,10,11->8 write FF clear
  );

  // ---------------------------------------------------------------- E5 7400: mode FF, ZX, ZY
  sn7400 E5 (
    .A1(zxzy_l),   .B1(hczy_l),   .Y1(ZYH),       // 1,2->3
    .A2(zx_l),     .B2(zxzy_l),   .Y2(ZXH),       // 4,5->6
    .A3(m0_l),     .B3(mode0_q),  .Y3(MODE1_L),   // 9,10->8   feedback via mode0_q
    .A4(MODE1_L),  .B4(m1_l),     .Y4(mode0_l)    // 12,13->11
  );

  // ---------------------------------------------------------------- E9 7400
  wire nc_e9_3, nc_e9_6;
  sn7400 E9 (
    .A1(HI),       .B1(HI),       .Y1(nc_e9_3),   // spare
    .A2(HI),       .B2(HI),       .Y2(nc_e9_6),   // spare
    .A3(za_l),     .B3(za_l),     .Y3(ZACH),      // 9,10->8
    .A4(ix_l),     .B4(ixdy_l),   .Y4(e9_11)      // 12,13->11
  );

  // ---------------------------------------------------------------- E10 7402
  sn7402 E10 (
    .A1(mode0_l),  .B1(e15_11),   .Y1(e10_1),     // 2,3->1   ~(mode 1 | AC >= RAM)
    .A2(e10_1),    .B2(x),        .Y2(e10_4),     // 5,6->4   A & (mode 1 | AC >= RAM)
    .A3(e9_11),    .B3(AUTO_INC_X_H), .Y3(IXH),   // 8,9->10
    .A4(MUX_B),    .B4(MUX_A),    .Y4(e10_13)     // 11,12->13
  );

  // ---------------------------------------------------------------- E6 74H11
  sn74h11 E6 (
    .A1(dy_l),  .B1(ixdy_l), .C1(dxdy_l), .Y1(DYH),    // 2,13,1->12
    .A2(dx_l),  .B2(dx_l),   .C2(dxdy_l), .Y2(DXH),    // 5,4,3->6
    .A3(e21_6), .B3(ia_l),   .C3(ia1_l),  .Y3(IACH)    // 9,10,11->8
  );

  // ---------------------------------------------------------------- E19 7400: DONE latch
  sn7400 E19 (
    .A1(e19_8),    .B1(e10_4),        .Y1(e19_3),     // 1,2->3   bit-7 write request (low)
    .A2(x),        .B2(TE),           .Y2(e19_6),     // 4,5->6   clear DONE at TE
    .A3(e19_6),    .B3(e19_11),       .Y3(e19_8),     // 9,10->8  ~DONE
    .A4(done_q),   .B4(DP2_LD_RAM_L), .Y4(e19_11)     // 12,13->11 feedback via done_q
  );

  // ---------------------------------------------------------------- E13 7474
  // half 1: write FF, D = E20-11, clock TW, clear TG; Q_N = DP2-LD RAM L
  // half 2: bell FF, toggled by CBFF L
  sn7474_sync E13 (
    .CLK(CLK),
    .D1(e20_11),  .CLK1(TW),     .PRE1_N(HI), .CLR1_N(e14_8),
    .D2(bell_q_n), .CLK2(cbff_l), .PRE2_N(r7), .CLR2_N(k1_l),
    .Q1(ld_ram_q), .Q1_N(DP2_LD_RAM_L), .Q2(bell_q), .Q2_N(bell_q_n)
  );

  // ---------------------------------------------------------------- E11 7400: MUX, M2U FF
  sn7400 E11 (
    .A1(e11_6),    .B1(te_l),     .Y1(M2U_L),     // 1,2->3
    .A2(m2u_dec_l), .B2(m2u_q),   .Y2(e11_6),     // 4,5->6   feedback via m2u_q
    .A3(u2m_l),    .B3(ac2m_l),   .Y3(MUX_A),     // 9,10->8
    .A4(b2m_l),    .B4(u2m_l),    .Y4(MUX_B)      // 12,13->11
  );

  // ---------------------------------------------------------------- E16 7400: RUF latch
  sn7400 E16 (
    .A1(TF),       .B1(e16_11),   .Y1(e16_3),     // 1,2->3
    .A2(e16_3),    .B2(ruf_q),    .Y2(e16_6),     // 4,5->6   feedback via ruf_q
    .A3(e16_6),    .B3(e16_11),   .Y3(RUF_L),     // 9,10->8
    .A4(TF),       .B4(u2m_l),    .Y4(e16_11)     // 12,13->11
  );

  // ---------------------------------------------------------------- E18 7400: CEN latch
  wire nc_e18_8, nc_e18_11;
  sn7400 E18 (
    .A1(cen_q),    .B1(hczy_l),   .Y1(e18_3),     // 1,2->3   feedback via cen_q
    .A2(en_c_l),   .B2(e18_3),    .Y2(CEN_L),     // 4,5->6
    .A3(HI),       .B3(HI),       .Y3(nc_e18_8),  // DP3
    .A4(HI),       .B4(HI),       .Y4(nc_e18_11)  // DP3
  );

  // ---------------------------------------------------------------- E12 7400
  wire nc_e12_8;
  sn7400 E12 (
    .A1(EOC),      .B1(UT),       .Y1(e12_3),     // 1,2->3   UTJ
    .A2(DP3_AC_EQ_RAM), .B2(DP3_AC_EQ_RAM), .Y2(e12_6),  // 4,5->6
    .A3(HI),       .B3(HI),       .Y3(nc_e12_8),  // DP3 (ADX)
    .A4(ac2m_l),   .B4(e12_6),    .Y4(e12_11)     // 12,13->11 AEMJ
  );

  // ---------------------------------------------------------------- E8 74150 flag mux
  // A (15) = D, B (14) = BC, C (13) = BB, D (11) = MODE0 L; strobe grounded
  sn74150 E8 (
    .E({KEY_UP_H, SYNC_L, r18, DP3_AC_EQ_RAM, DP3_ADX, DP3_AC_LT_RAM, e12_11, UR,
        TSC_L, e12_3, cop_l, CCF_L, HZ60_J, key_click_l, DP3_TAB, CSF_L}),
    .A(d_b), .B(BC), .C(BB), .D(mode0_l), .G_N(LO),
    .W(FLAG_L)
  );

endmodule
