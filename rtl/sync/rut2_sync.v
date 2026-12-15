// rut2_sync.v -- VT52 ROM, UART & TIMING board 5411743, sheet 3 of 4 ("RUT2").
//
// Synchronous twin of rtl/boards/rut2.v, for FPGAs (generated from it, then
// edited by hand). Same chips and nets; the counters and flip-flops are the
// rtl/sync twins on the common clock CLK (2 x dot clock), pull-up nets are plain
// wires, and a released open-collector or jumper line reads 1.
//
// Structural netlist traced from drawing MP00035 page 20 (D-CS-5411743-0-1
// rev L). ICs are instances named by E-number; nets carry the schematic names.
// Edge connector pins (J1, J2, J4, J5) and cross-sheet signals are ports.
//
// Contents of the sheet:
//   E44        TR1402A UART (rtl/uart/tr1402_sync.v, ported from TR1602.vhd in vt100-fpga;
//              rtl/uart/tr1402_stub.v is the inactive black box it replaced)
//   S1, S2     baud-rate rotary switches (two wafers each), S3 parity/bit 8,
//              S4 key click, W5 bit 8 mark/space, W6 even/odd parity
//   E31,E35    receive path (on-line / off-line / local copy), transmit data,
//              break key, two stop bits
//   E40,E41    B register: 7495s loaded from DO0-DO6 by M2B
//   E36,E32,E28,E24  74153 DI bus mux: per bit, MUX B:MUX A selects
//              0 = misc input (D..H, or keyboard mode bits for DI6/DI5),
//              1 = AC bus, 2 = B register, 3 = UART received data
//   E8,E39     keyboard mode bits (RUT3-B/C gated by MODE 1 L / CTRL or CFF)
//   W2,W3,W4   keyboard type jumpers (CTRL KEY L routing)
//
// UART data numbering: the drawing's RD0..RD7 and XD0..XD7 are the chip's
// RR1..RR8 and TR1..TR8 (pins 12..5 and 26..33).
//
// Switch and jumper settings are parameters (1 = closed / inserted).
//   S1 = 1..7  transmit rate. 1-3: same as S2 (1 also OFF-LINE, 2 also local
//              copy, 3 on-line full duplex); 4 = 300, 5 = 150, 6 = 75, 7 = 4800
//   S2 = 1..7  receive rate, positions A..G: A, C = same as S1; B = 110 (and two
//              stop bits); D = 600; E = 1200; F = 2400; G = 9600
//   The drawing shows S1 = 1, S2 = D (600 baud, off-line).
//   S3 = 1     7 data bits + parity (NB1 = NP = 0); 0 = 8 bits, no parity
//   S4 = 1     key click off (KEY CLICK L grounded)
//   W5 = 1     8th data bit spacing; 0 = marking
//   W6 = 1     odd parity; 0 = even
//   W2/W3/W4   VT61/VT50H keyboard 5411170: W2 = 0, W3 = 1, W4 = 1 (default)
//              VT51 keyboard 5410893:       W2 = 1, W3 = 0, W4 = 0
// Pull-up resistors are modelled with wire nets.
//
// Not modelled: the connector-to-connector feedthroughs on this sheet (power,
// -12 V, KEY UP H J5-10 -> J1-15, VID Z H J3-6/7 -> J1-20/21); they have no logic.

`timescale 1ns/1ps

module rut2_sync #(
  parameter S1 = 1,
  parameter S2 = 4,          // D = 600 baud
  parameter S3 = 1,
  parameter S4 = 0,
  parameter W2 = 0,
  parameter W3 = 1,
  parameter W4 = 1,
  parameter W5 = 0,
  parameter W6 = 0
) (
  input  wire CLK,              // common system clock (2x dot clock)
  // from RUT1
  input  wire RUT1_INIT_H,
  input  wire RUT1_CFF_L,
  input  wire B9600, B4800, B2400, B1200, B600, B300, B150, B110, B75,
  // from RUT3 (microcode ROM bits)
  input  wire RUT3_B,
  input  wire RUT3_C,
  // J1
  input  wire MODE1_L,          // J1-8
  // J2: DP board
  input  wire [6:0] DO,         // J2-14,15,16,17,13,12,11 (DO0..DO6)
  input  wire M2B,              // J2-18  load B register
  input  wire M2U,              // J2-6   load UART transmitter (LD XD)
  input  wire RUFL,             // J2-3   clear R DONE
  input  wire MUX_A,            // J2-43  DI mux select, low bit
  input  wire MUX_B,            // J2-44  DI mux select, high bit
  input  wire [4:0] DSEL,       // J2-25,28,33,36,41: signals D,E,F,G,H -> DI4..DI0
  input  wire [6:0] AC,           // J2-40,37,32,29,24,22,19 (AC0..AC6); AC0-5 also J5-3..8
  output wire [6:0] DI,         // J2-42,35,34,27,26,21,20 (DI0..DI6)
  output wire [4:0] B,          // J2-39,38,31,30,23 (B0..B4)
  output wire UR,               // J2-4   R DONE (UART data available)
  output wire UT,               // J2-5   X RDY (transmitter buffer empty)
  output wire EOC,              // J2-7
  output wire KEY_CLICK_L,      // J2-2   S4
  // J4: EIA / 20 mA interface
  input  wire REC_DATA_H,       // J4-5
  output wire TRANS_DATA_L,     // J4-7
  // Not on the board: a line in parallel with S1 wafer B position 1, so an
  // FPGA top can switch on-line/off-line at run time. Low = off-line.
  input  wire OFF_LINE_L,
  // J5: keyboard
  input  wire CTRL_KEY_L,       // J5-1   R20 pull-up
  input  wire BRK_KEY_L         // J5-2   R18 pull-up
);

  wire HI = 1'b1;
  wire LO = 1'b0;

  // ---------------------------------------------------------------- pull-ups
  wire brk_key_l;   assign brk_key_l = BRK_KEY_L;   // R18
  wire ctrl_key_l;                                  // R20
  wire kbd_n;                                       // E8-1/2 input (W2/W3 node)
  wire off_line_l;                                  // R19
  wire fdx_lc_l;                                    // R17 FULL-DUPLEX WITH LOCAL COPY L
  wire two_sb_l;                                    // R24 (2 STOP BITS L)
  wire nb1_np;                                      // S3 common (UART inputs float high)
  wire xd7;                                         // W5 (UART input floats high)
  wire eps;                                         // W6
  wire xclk, rclk;                                  // R45, R46

  // keyboard jumpers: W2 CTRL KEY <-> node, W3 RUT1-CFF L -> node, W4 CTRL KEY <-> AC6.
  // The wired node is the AND of whatever is strapped to it (each line pulls low).
  // In this version CTRL KEY L and AC are inputs; with W4 the DI mux reads the
  // node in place of AC6.
  wire kbd_drv = W3 ? RUT1_CFF_L : 1'b1;
  assign ctrl_key_l = CTRL_KEY_L & (W4 ? AC[6] : 1'b1) & (W2 ? kbd_drv : 1'b1);
  assign kbd_n      = W2 ? ctrl_key_l : kbd_drv;
  wire   ac6        = W4 ? ctrl_key_l : AC[6];

  // ---------------------------------------------------------------- S1 / S2
  // Wafer A of S2 picks the receive clock; positions A and C take S1's clock.
  // Wafer A of S1 picks the transmit clock; positions 1-3 take S2's clock.
  // (Both on "the other one" leaves both clocks floating high, as on the board.)
  wire s2_follows = (S2 == 1) || (S2 == 3);
  wire s1_follows = (S1 <= 3);
  assign rclk = s2_follows ? (s1_follows ? 1'b1 : xclk) :
                (S2 == 2) ? B110  : (S2 == 4) ? B600  : (S2 == 5) ? B1200 :
                (S2 == 6) ? B2400 : B9600;
  assign xclk = s1_follows ? (s2_follows ? 1'b1 : rclk) :
                (S1 == 4) ? B300 : (S1 == 5) ? B150 : (S1 == 6) ? B75 : B4800;
  // Wafer B: S1 grounds OFF-LINE L at 1 and local copy at 2; S2 grounds
  // 2 STOP BITS L at B.
  assign off_line_l = (S1 == 1) ? 1'b0 : OFF_LINE_L;
  assign fdx_lc_l   = (S1 == 2) ? 1'b0 : 1'b1;
  assign two_sb_l   = (S2 == 2) ? 1'b0 : 1'b1;

  assign nb1_np      = S3 ? 1'b0 : 1'b1;
  assign xd7         = W5 ? 1'b0 : 1'b1;
  assign eps         = W6 ? 1'b0 : 1'b1;
  assign KEY_CLICK_L = S4 ? 1'b0 : 1'b1;

  // ---------------------------------------------------------------- nets
  wire serial_in, serial_out, e35_6, e35_8, two_sb;
  wire [8:1] rd;
  wire dav, pe, fe, ovr, tbmt;
  wire [6:0] bq;                      // B register B0..B6
  wire e41_qd;                        // E41 pin 10, not used
  wire e8_3, e8_6, e39_6, e39_3, mode_b, mode_c;
  wire e24_9;
  wire nc_e8_11, nc_e8_8, nc_e39_y;

  // ---------------------------------------------------------------- E35 7400
  // 1,2->3 2 stop bits; 4,5->6 break; 9,10->8 loopback; 12,13->11 TRANS DATA L
  sn7400 E35 (
    .A1(two_sb_l),   .B1(two_sb_l),  .Y1(two_sb),
    .A2(serial_out), .B2(brk_key_l), .Y2(e35_6),
    .A3(off_line_l), .B3(fdx_lc_l),  .Y3(e35_8),
    .A4(off_line_l), .B4(e35_6),     .Y4(TRANS_DATA_L)
  );

  // ---------------------------------------------------------------- E31 74H50
  // 2,3 / 4,5 -> 6: SERIAL IN = ~((REC DATA & on-line) | (loopback & ~SO))
  sn74h50 E31 (
    .A1(LO), .B1(LO), .C1(LO), .D1(LO), .X1(LO), .Y1(),          // section 1: other sheet
    .A2(REC_DATA_H), .B2(off_line_l), .C2(e35_8), .D2(e35_6),
    .Y2(serial_in)
  );

  // ---------------------------------------------------------------- E44 UART
  tr1402_sync E44 (
    .CLK(CLK),
    .MR(RUT1_INIT_H),                                   // 21
    .CRL(HI), .PI(nb1_np), .SBS(two_sb),                // 34, 35, 36
    .WLS2(HI), .WLS1(nb1_np), .EPE(eps),                // 37, 38, 39
    .TRC(xclk), .TR({xd7, DO}), .THRL(M2U),             // 40, 33..26, 23
    .TRO(serial_out), .THRE(tbmt), .TRE(EOC),           // 25, 22, 24
    .RRC(rclk), .RI(serial_in), .DRR(RUFL),             // 17, 20, 18
    .RRD(LO), .SFD(LO),                                 // 4, 16
    .RR(rd), .DR(dav), .PE(pe), .FE(fe), .OE(ovr)       // 5..12, 19, 13, 14, 15
  );
  assign UR = dav;
  assign UT = tbmt;

  // ---------------------------------------------------------------- B register
  // Mode high (R26): parallel load on the falling edge of M2B.
  wire r26 = 1'b1;
  sn7495_sync E41 (.CLK(CLK),
    .SER(LO), .A(DO[6]), .B(DO[5]), .C(DO[4]), .D(LO), .MODE(r26),
    .CLK1_N(HI), .CLK2_N(M2B),
    .QA(bq[6]), .QB(bq[5]), .QC(bq[4]), .QD(e41_qd)
  );
  sn7495_sync E40 (.CLK(CLK),
    .SER(LO), .A(DO[3]), .B(DO[2]), .C(DO[1]), .D(DO[0]), .MODE(r26),
    .CLK1_N(HI), .CLK2_N(M2B),
    .QA(bq[3]), .QB(bq[2]), .QC(bq[1]), .QD(bq[0])
  );
  assign B = bq[4:0];

  // ---------------------------------------------------------------- keyboard mode bits
  // E8 1,2->3 and 4,5->6 (7400; gates 8-13 are on RUT1)
  sn7400 E8 (
    .A1(kbd_n), .B1(kbd_n),   .Y1(e8_3),
    .A2(e8_3),  .B2(MODE1_L), .Y2(e8_6),
    .A3(HI),    .B3(HI),      .Y3(nc_e8_8),    // RUT1
    .A4(HI),    .B4(HI),      .Y4(nc_e8_11)    // RUT1
  );
  // E39: 4,5->6 and 9,10->8: RUT3-B gated; 1,2->3 and 12,13->11: RUT3-C gated
  sn7400 E39 (
    .A1(RUT3_C), .B1(e8_6),  .Y1(e39_3),
    .A2(e8_6),   .B2(RUT3_B), .Y2(e39_6),
    .A3(e39_6),  .B3(e39_6), .Y3(mode_b),
    .A4(e39_3),  .B4(e39_3), .Y4(mode_c)
  );

  // ---------------------------------------------------------------- DI mux
  // C[0] = A0 (misc), C[1] = B0 (AC), C[2] = C0 (B register), C[3] = D0 (RD)
  sn74153 E36 (
    .C1({rd[7], bq[6], ac6, mode_b}), .C2({rd[6], bq[5], AC[5], mode_c}),
    .A(MUX_A), .B(MUX_B), .G1_N(LO), .G2_N(LO), .Y1(DI[6]), .Y2(DI[5])
  );
  sn74153 E32 (
    .C1({rd[5], bq[4], AC[4], DSEL[4]}), .C2({rd[4], bq[3], AC[3], DSEL[3]}),
    .A(MUX_A), .B(MUX_B), .G1_N(LO), .G2_N(LO), .Y1(DI[4]), .Y2(DI[3])
  );
  sn74153 E28 (
    .C1({rd[3], bq[2], AC[2], DSEL[2]}), .C2({rd[2], bq[1], AC[1], DSEL[1]}),
    .A(MUX_A), .B(MUX_B), .G1_N(LO), .G2_N(LO), .Y1(DI[2]), .Y2(DI[1])
  );
  sn74153 E24 (
    .C1({rd[1], bq[0], AC[0], DSEL[0]}), .C2(4'b0000),     // section 2 unused here
    .A(MUX_A), .B(MUX_B), .G1_N(LO), .G2_N(LO), .Y1(DI[0]), .Y2(e24_9)
  );

endmodule
