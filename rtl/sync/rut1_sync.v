// rut1_sync.v -- VT52 ROM, UART & TIMING board 5411743, sheet 2 of 4 ("RUT1").
//
// Synchronous twin of rtl/boards/rut1.v, for FPGAs (generated from it, then
// edited by hand). Same chips and nets; the counters and flip-flops are the
// rtl/sync twins on the common clock CLK (2 x dot clock), pull-up nets are plain
// wires, and a released open-collector or jumper line reads 1.
//
// Structural netlist traced from drawing MP00035 page 19 (D-CS-5411743-0-1
// rev L). Every IC on the sheet is an instance of its TTL model, named by
// its E-number; nets carry the schematic signal names. Edge connector pins
// (J1, J2, J3, J6) and the sheet's cross-references (RUT1-xxx) are ports.
//
// Contents of the sheet:
//   E1        13.824 MHz oscillator: a port (OSC, E1 pin 3); drive it with
//             rtl/misc/osc.v. Gated by DIS OSC L / EXT H (E9)
//   Q1        power-up reset -> INIT H, INIT L, B INIT L (E9, E30)
//   E2,E3     9-state walking-zero ring counter (dot clock / 9 = 1.536 MHz)
//   E10,E6    time states TE TF TW TG TH TJ, T2H, EN CYCLE H
//   E27       /10 -> 153.6 kHz (9600 baud x16), EN CYCLE L
//   E18       /10 -> 15.36 kHz HORIZ
//   E20,E15,E16  horizontal sync one-shot and H FLY latch
//   E14,E16,E19,E20,E8  video latch, AUTO INC X, VSR LD, CURSOR LD, CFF
//   E13,E11   baud rate taps 4800..75, E7 110 baud
//   E5,E4,E25 vertical (frame) counter, VERT H, 60/50 Hz jumper W7
//   E22,E30   TSC L: once per frame, re-aligns the horizontal and baud counters
//
// Gates of E8, E14, E22, E25 and E30 that are drawn on other sheets have their
// inputs tied high here; they get wired when RUT2/RUT3 are added.
//
// Jumpers are parameters, 1 = inserted (the drawing's "0").
//   W8/W9/W10  VSR LD timing: W8 -> ring tap R1 (QB, default), W9 -> R0 (QA),
//              W10 -> R2 (QC)
//   W11        ring counter feedback (always in on a working unit)
//   W7         in = 50 Hz unit, out = 60 Hz unit
// Pull-up resistors are modelled with wire nets, so unconnected inputs read 1.
//
// Power-up: the RC network on Q1 is replaced by POR_NS of reset after time 0.
// The cursor latch (E8) has no INIT, as on the real board; ZCAV clears it.
//
// Reads that rest on the function rather than on a clean scan line:
//   - E7 load inputs: D0, D2 to R27, D1, D3 to ground (load 5, /11 = 109 baud,
//     matching the RUT1-110 label). The scan shows D1-D3 bridged across D2.
//   - E5 load inputs: D0, D3 ground, D1 = W7 net, D2 high (load 6 or 4,
//     /10 = 60 Hz or /12 = 50 Hz, matching the W7 table).
//   - E27 is clocked by ring tap R7 (E2 QH, pin 13), not by E3-8.

`timescale 1ns/1ps

module rut1_sync #(
  parameter W7  = 0,            // 0 = 60 Hz unit, 1 = 50 Hz unit
  parameter W8  = 1,
  parameter W9  = 0,
  parameter W10 = 0,
  parameter W11 = 1,
  parameter POR_CYC = 64          // power-up reset length, in CLK cycles
) (
  input  wire CLK,              // common system clock (2x dot clock)
  // E1 crystal oscillator output (pin 3), 13.824 MHz
  input  wire OSC,
  // J3 (inputs with pull-ups on this sheet)
  input  wire DIS_OSC_L,        // J3-9   R14 pull-up: stop the crystal
  input  wire EXT_H,            // J3-11  R15 pull-up: external clock in
  input  wire R_INIT_H,         // J3-10  remote reset
  // J1 inputs
  input  wire SVID,             // J1-5   set video latch (active low)
  input  wire ZCAV,             // J1-7   clear cursor and video latches (active low)
  input  wire SCFF,             // J1-6   set cursor flip-flop (active low)

  // clock
  output wire B_OSC_A,          // J1-22  buffered dot clock
  // time states
  output wire TE,               // J1-12  (RUT1-TE)
  output wire TF,               // J1-10
  output wire TW,               // J2-54  (RUT1-TW)
  output wire TG,               // J1-11
  output wire TH,               // J2-55  (RUT1-TH)
  output wire TJ,               // RUT1-TJ
  output wire T2H,              // J1-9
  output wire EN_CYCLE_L,       // J6-3
  // video timing
  output wire HORIZ_L,          // J1-1
  output wire SYNC_L,           // J1-2
  output wire H_FLY_H,          // J6-2
  output wire VERT_H,           // J2-50
  output wire TSC_L,            // J2-52
  output wire AUTO_INC_X_H,     // J1-4
  output wire VSR_LD_H,         // J1-13
  output wire CURSOR_LD_H,      // J1-3
  output wire CFF_L,            // RUT1-CFF L
  output wire HZ60_J,           // J1-14  60HJ: W7 jumper net
  // baud clocks (16x), to the S1/S2 speed switches on RUT2
  output wire B9600,            // RUT1-9600 (S2 G)
  output wire B4800,            // RUT1-4800 (S1 7)
  output wire B2400,            // RUT1-2400 (S2 F)
  output wire B1200,            // RUT1-1200 (S2 E)
  output wire B600,             // RUT1-600  (S2 D)
  output wire B300,             // RUT1-300  (S1 4)
  output wire B150,             // RUT1-150  (S1 5)
  output wire B110,             // RUT1-110  (S2 B)
  output wire B75,              // RUT1-75   (S1 6)
  // reset
  output wire INIT_H,           // RUT1-INIT H
  output wire INIT_L,           // J6-4, RUT1-INIT L
  output wire BINIT_L           // RUT1-B INIT L
);

  wire HI = 1'b1;
  wire LO = 1'b0;

  // ---------------------------------------------------------------- pull-ups
  wire dis_osc_l;  assign dis_osc_l = DIS_OSC_L;   // R14
  wire ext_h;      assign ext_h     = EXT_H;       // R15
  wire r_init_h;   assign r_init_h  = R_INIT_H;    // R22/R23 divider to ground

  // ---------------------------------------------------------------- reset (Q1)
  // Q1 conducts while C32 charges at power-up, or while R INIT H is high;
  // its collector (R25 pull-up) then pulls E9-1/2 low.
  reg [7:0] por_cnt = 8'd0;
  reg por = 1'b1;
  always @(posedge CLK)
    if (por_cnt != POR_CYC[7:0]) por_cnt <= por_cnt + 8'd1;
    else                         por <= 1'b0;
  wire q1_col = ~(por | r_init_h);

  // ---------------------------------------------------------------- nets
  wire osc = OSC;                   // E1-3
  wire e9_11;                       // gated oscillator
  wire ring_a, ring_b, ring_c, ring_d, ring_e, ring_f, ring_g, ring_h; // E2 QA..QH
  wire e3_8;                        // all-ones detect (ring feedback)
  wire ds;                          // E2 serial input, via W11
  wire vsr_t;                       // W8/W9/W10 jumper bus (VSR LD timing)
  wire en_cycle_h;                  // E10-13

  wire e27_qa, e27_qb, e27_qc, e27_qd, e27_co;
  wire e27_ld_n;                    // E30-8
  wire qd_n;                        // E30-11: ~E27 QD (153.6 kHz)

  wire e18_qa, e18_qb, e18_qc, e18_qd;
  wire cnt_clr;                     // E22-8: clears E18, E13, E11
  wire horiz_h;                     // E16-3
  wire sync_q;                      // E20-5
  wire e15_3, e15_11, e15_6;

  wire vid;                         // E16-11 video latch
  wire vid_n;                       // E14-6
  wire e16_8, e16_6, e19_13;
  wire vsr_q, vsr_q_n;              // E20-9 / E20-8
  wire e8_8;

  wire e13_qa, e13_qb, e13_qc, e13_qd;
  wire e11_qa, e11_qb, e11_qc, e11_qd;
  wire e7_qa, e7_qb, e7_qc, e7_qd, e7_co, e7_ld_n;
  wire e5_qa, e5_qb, e5_qc, e5_qd, e5_co, e5_ld_n, e5_clk;
  wire e4_6, e4_12, e4_8;
  wire e22_q1, e22_q1_n;            // spare half (other sheet)
  wire nc_e8_3, nc_e8_6, nc_e14_12, nc_e14_8, nc_e25_12, nc_e25_6, nc_e30_6;

  wire hz60_j;                      // R37 pull-up, W7 to ground when in
  assign hz60_j = W7 ? 1'b0 : 1'b1;
  assign HZ60_J = hz60_j;

  // ---------------------------------------------------------------- E9 7400
  // 13,12->11 osc gate; 9,10->8 B OSC A; 1,2->3 INIT H; 4,5->6 INIT L
  sn7400 E9 (
    .A1(q1_col), .B1(q1_col), .Y1(INIT_H),
    .A2(INIT_H), .B2(INIT_H), .Y2(INIT_L),
    .A3(e9_11),  .B3(ext_h),  .Y3(B_OSC_A),
    .A4(dis_osc_l), .B4(osc), .Y4(e9_11)
  );

  // ---------------------------------------------------------------- ring counter
  assign ds = W11 ? e3_8 : 1'b1;    // open input floats high

  sn74164_sync E2 (.CLK(CLK),
    .A(ds), .B(ds), .CK(B_OSC_A), .CLR_N(INIT_L),
    .QA(ring_a), .QB(ring_b), .QC(ring_c), .QD(ring_d),
    .QE(ring_e), .QF(ring_f), .QG(ring_g), .QH(ring_h)
  );

  // E3 pins as drawn: 1=QD 2=QC 3=QB 4=QA 5=QF 6=QG 11=QH 12=QE
  sn7430 E3 (
    .A(ring_d), .B(ring_c), .C(ring_b), .D(ring_a),
    .E(ring_f), .F(ring_g), .G(ring_h), .H(ring_e),
    .Y(e3_8)
  );

  // W8/W9/W10: inserted jumpers short their ring tap to the bus.
  assign vsr_t = (W9  ? ring_a : 1'b1) &
                 (W8  ? ring_b : 1'b1) &
                 (W10 ? ring_c : 1'b1);

  // ---------------------------------------------------------------- time states
  // E10 7402: 2,3->1 TF; 5,6->4 T2H; 8,9->10 TE; 11,12->13 EN CYCLE H
  sn7402 E10 (
    .A1(EN_CYCLE_L), .B1(ring_b),     .Y1(TF),
    .A2(ring_b),     .B2(ring_b),     .Y2(T2H),
    .A3(ring_a),     .B3(EN_CYCLE_L), .Y3(TE),
    .A4(EN_CYCLE_L), .B4(EN_CYCLE_L), .Y4(en_cycle_h)
  );

  // E6 7402: 2,3->1 TJ; 5,6->4 TW; 8,9->10 TG; 11,12->13 TH
  sn7402 E6 (
    .A1(ring_f),     .B1(en_cycle_h), .Y1(TJ),
    .A2(EN_CYCLE_L), .B2(ring_g),     .Y2(TW),
    .A3(ring_c),     .B3(en_cycle_h), .Y3(TG),
    .A4(en_cycle_h), .B4(ring_d),     .Y4(TH)
  );

  // ---------------------------------------------------------------- E27 /10
  // Counts 0..9 at 1.536 MHz; reloads 0 when QA & QD (count 9).
  sn74161_sync E27 (.CLK(CLK),
    .CK(ring_h), .CLR_N(BINIT_L), .LOAD_N(e27_ld_n), .ENP(HI), .ENT(HI),
    .A(LO), .B(LO), .C(LO), .D(LO),
    .QA(e27_qa), .QB(e27_qb), .QC(e27_qc), .QD(e27_qd), .RCO(e27_co)
  );
  assign EN_CYCLE_L = e27_qa;
  assign B9600      = e27_qc;

  // E30 7400: 9,10->8 E27 load; 12,13->11 ~QD; 1,2->3 B INIT L
  sn7400 E30 (
    .A1(INIT_H), .B1(INIT_H), .Y1(BINIT_L),
    .A2(HI),     .B2(HI),     .Y2(nc_e30_6),      // other sheet
    .A3(e27_qa), .B3(e27_qd), .Y3(e27_ld_n),
    .A4(e27_qd), .B4(e27_qd), .Y4(qd_n)
  );

  // ---------------------------------------------------------------- E18 /10 HORIZ
  // Bi-quinary: CKB from 153.6 kHz, QD -> CKA, QA is a square 15.36 kHz.
  sn7490_sync E18 (.CLK(CLK),
    .CKA_N(e18_qd), .CKB_N(e27_qd),
    .R01(cnt_clr), .R02(cnt_clr), .R91(LO), .R92(LO),
    .QA(e18_qa), .QB(e18_qb), .QC(e18_qc), .QD(e18_qd)
  );
  assign HORIZ_L = e18_qa;

  // ---------------------------------------------------------------- E16 7400
  // 1,2->3 HORIZ H; 4,5->6 VSR LD gate; 9,10->8 AUTO INC X; 12,13->11 video latch
  sn7400 E16 (
    .A1(HORIZ_L), .B1(HORIZ_L), .Y1(horiz_h),
    .A2(vsr_q),   .B2(CFF_L),   .Y2(e16_6),
    .A3(T2H),     .B3(vid),     .Y3(e16_8),
    .A4(vid_n),   .B4(SVID),    .Y4(vid)
  );

  // ---------------------------------------------------------------- E20 7474
  // 1-6: sync one-shot, set by HORIZ, cleared by the next 153.6 kHz QD high.
  // 8-13: VSR LD flip-flop, clocked by the jumper-selected ring tap.
  sn7474_sync E20 (.CLK(CLK),
    .D1(HI),      .CLK1(horiz_h), .PRE1_N(HI), .CLR1_N(qd_n),
    .D2(e19_13),  .CLK2(vsr_t),   .PRE2_N(HI), .CLR2_N(INIT_L),
    .Q1(sync_q),  .Q1_N(SYNC_L),  .Q2(vsr_q),  .Q2_N(vsr_q_n)
  );

  // ---------------------------------------------------------------- gate latches
  // The three cross-coupled gate latches (H FLY, video, CFF) would be
  // combinational loops on an FPGA. Each one's feedback input is taken from a
  // copy of its output registered on CLK: the output still responds at once to
  // set and clear, and the register holds the state between them (inputs last
  // longer than one CLK period, so this behaves as the latch does).
  reg h_fly_q = 1'b0, vid_q = 1'b0, cff_q = 1'b1;
  always @(posedge CLK) begin
    h_fly_q <= H_FLY_H;
    vid_q   <= vid;
    cff_q   <= CFF_L;
  end

  // ---------------------------------------------------------------- E15 7400 H FLY
  // 1,2->3 end of flyback; 12,13->11 start (during sync); 4,5->6 / 9,10->8 latch
  sn7400 E15 (
    .A1(e27_qb), .B1(e18_qc),  .Y1(e15_3),
    .A2(e15_3),  .B2(h_fly_q), .Y2(e15_6),     // feedback via h_fly_q
    .A3(e15_6),  .B3(e15_11),  .Y3(H_FLY_H),
    .A4(sync_q), .B4(e27_qb),  .Y4(e15_11)
  );

  // ---------------------------------------------------------------- E14 74H10
  // 3,4,5->6: other half of the video latch (cleared by ZCAV or INIT L)
  sn74h10 E14 (
    .A1(HI),   .B1(HI),  .C1(HI),    .Y1(nc_e14_12),   // other sheet
    .A2(INIT_L), .B2(vid_q), .C2(ZCAV), .Y2(vid_n), // feedback via vid_q
    .A3(HI),   .B3(HI),  .C3(HI),    .Y3(nc_e14_8)     // other sheet
  );

  // ---------------------------------------------------------------- E19 7402
  // 2,3->1 CURSOR LD; 5,6->4 VSR LD; 8,9->10 AUTO INC X; 11,12->13 VSR LD data
  sn7402 E19 (
    .A1(CFF_L),   .B1(vsr_q_n), .Y1(CURSOR_LD_H),
    .A2(vsr_t),   .B2(e16_6),   .Y2(VSR_LD_H),
    .A3(e16_8),   .B3(H_FLY_H), .Y3(AUTO_INC_X_H),
    .A4(H_FLY_H), .B4(vid_n),   .Y4(e19_13)
  );

  // ---------------------------------------------------------------- E8 7400 CFF
  // 12,13->11 and 9,10->8: cursor flip-flop, set by SCFF, cleared by ZCAV
  sn7400 E8 (
    .A1(HI),    .B1(HI),    .Y1(nc_e8_3),     // other sheet
    .A2(HI),    .B2(HI),    .Y2(nc_e8_6),     // other sheet
    .A3(SCFF),  .B3(cff_q), .Y3(e8_8),        // feedback via cff_q
    .A4(e8_8),  .B4(ZCAV),  .Y4(CFF_L)
  );

  // ---------------------------------------------------------------- baud dividers
  // E13: CKB 153.6 kHz -> QB 4800, QC 2400, QD 1200; QD -> CKA -> QA 600
  sn7493_sync E13 (.CLK(CLK),
    .CKA_N(e13_qd), .CKB_N(e27_qd), .R01(cnt_clr), .R02(cnt_clr),
    .QA(e13_qa), .QB(e13_qb), .QC(e13_qc), .QD(e13_qd)
  );
  // E11: CKB 600 -> QB 300, QC 150, QD 75; QD -> CKA -> QA (600 Hz, frame clock)
  sn7493_sync E11 (.CLK(CLK),
    .CKA_N(e11_qd), .CKB_N(e13_qa), .R01(cnt_clr), .R02(cnt_clr),
    .QA(e11_qa), .QB(e11_qb), .QC(e11_qc), .QD(e11_qd)
  );
  assign B4800 = e13_qb;
  assign B2400 = e13_qc;
  assign B1200 = e13_qd;
  assign B600  = e13_qa;
  assign B300  = e11_qb;
  assign B150  = e11_qc;
  assign B75   = e11_qd;

  // E7: 19.2 kHz / 11 (reload 5 on carry) = 1745 Hz = 109 baud x16.
  // D0 and D2 pulled up by R27, D1 and D3 grounded.
  wire r27 = 1'b1;                         // R27 1K to +5 V
  sn74161_sync E7 (.CLK(CLK),
    .CK(e13_qd), .CLR_N(INIT_L), .LOAD_N(e7_ld_n), .ENP(r27), .ENT(r27),
    .A(r27), .B(LO), .C(r27), .D(LO),
    .QA(e7_qa), .QB(e7_qb), .QC(e7_qc), .QD(e7_qd), .RCO(e7_co)
  );
  assign B110 = e7_qd;

  // ---------------------------------------------------------------- vertical
  // E5 counts the 600 Hz frame clock: reload 6 (60 Hz, /10) or 4 (50 Hz, /12).
  sn74161_sync E5 (.CLK(CLK),
    .CK(e5_clk), .CLR_N(INIT_L), .LOAD_N(e5_ld_n), .ENP(r27), .ENT(r27),
    .A(LO), .B(hz60_j), .C(r27), .D(LO),
    .QA(e5_qa), .QB(e5_qb), .QC(e5_qc), .QD(e5_qd), .RCO(e5_co)
  );

  // E4 7404: 1->2 E7 reload; 3->4 E5 clock; 5->6 ~75; 9->8 spare;
  //          11->10 E5 reload; 13->12 TSC clock
  sn7404 E4 (
    .A1(e7_co),  .Y1(e7_ld_n),
    .A2(e11_qa), .Y2(e5_clk),
    .A3(e11_qd), .Y3(e4_6),
    .A4(HI),     .Y4(e4_8),
    .A5(e5_co),  .Y5(e5_ld_n),
    .A6(e5_qd),  .Y6(e4_12)
  );

  // E25 74H11 9,10,11->8: VERT H
  sn74h11 E25 (
    .A1(HI),    .B1(HI),   .C1(HI),     .Y1(nc_e25_12),   // other sheet
    .A2(HI),    .B2(HI),   .C2(HI),     .Y2(nc_e25_6),    // other sheet
    .A3(e5_co), .B3(e4_6), .C3(e11_qa), .Y3(VERT_H)
  );

  // E22 8-13: TSC. Set (TSC L low) once per frame when E5 reloads; released by
  // the next 153.6 kHz QD high. While set, Q_N clears E18, E13 and E11.
  sn7474_sync E22 (.CLK(CLK),
    .D1(HI),  .CLK1(HI),    .PRE1_N(HI),   .CLR1_N(HI),      // 1-6 other sheet
    .D2(LO),  .CLK2(e4_12), .PRE2_N(qd_n), .CLR2_N(INIT_L),
    .Q1(e22_q1), .Q1_N(e22_q1_n), .Q2(TSC_L), .Q2_N(cnt_clr)
  );

endmodule
