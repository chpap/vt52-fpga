// tb_rut2 -- RUT2 sheet driven by a real RUT1 sheet (clocks, INIT, CFF).
// The UART is the inactive stub, so this checks the wiring around it:
// baud switches, serial routing, B register, DI mux, keyboard jumpers.
`timescale 1ns/1ps
module tb_rut2;
  `include "check.vh"

  // ---- RUT1 supplies the baud clocks, INIT and CFF
  wire OSC;
  osc #(.FREQ_MHZ(13.824)) E1 (.OUT(OSC));
  wire B9600, B4800, B2400, B1200, B600, B300, B150, B110, B75;
  wire INIT_H, CFF_L;
  rut1 r1 (.OSC(OSC), .DIS_OSC_L(1'b1), .EXT_H(1'b1), .R_INIT_H(1'b0),
    .SVID(1'b1), .ZCAV(1'b1), .SCFF(1'b1), .CFF_L(CFF_L), .INIT_H(INIT_H),
    .B9600(B9600), .B4800(B4800), .B2400(B2400), .B1200(B1200), .B600(B600),
    .B300(B300), .B150(B150), .B110(B110), .B75(B75));

  // ---- common stimulus
  reg  [6:0] DO = 0, ac_drv = 0;
  reg        ac_en = 1'b1;
  reg        M2B = 1, M2U = 1, RUFL = 1, MUX_A = 0, MUX_B = 0;
  reg  [4:0] DSEL = 0;
  reg        RUT3_B = 0, RUT3_C = 0, MODE1_L = 1, REC_DATA_H = 0, BRK_KEY_L = 1, OFF_LINE_L = 1;
  wire [6:0] AC = ac_en ? ac_drv : 7'bz;

  `define RUT2_PORTS(sfx) \
    .RUT1_INIT_H(INIT_H), .RUT1_CFF_L(CFF_L), \
    .B9600(B9600), .B4800(B4800), .B2400(B2400), .B1200(B1200), .B600(B600), \
    .B300(B300), .B150(B150), .B110(B110), .B75(B75), \
    .RUT3_B(RUT3_B), .RUT3_C(RUT3_C), .MODE1_L(MODE1_L), \
    .DO(DO), .M2B(M2B), .M2U(M2U), .RUFL(RUFL), .MUX_A(MUX_A), .MUX_B(MUX_B), \
    .DSEL(DSEL), .AC(AC), .REC_DATA_H(REC_DATA_H), .BRK_KEY_L(BRK_KEY_L), .OFF_LINE_L(OFF_LINE_L)

  // A: as drawn -- 600 baud, off-line, VT61 keyboard jumpers
  wire [6:0] DI_a; wire [4:0] B_a; wire UR_a, UT_a, EOC_a, KC_a, TD_a, CK_a;
  rut2 ua (`RUT2_PORTS(a), .DI(DI_a), .B(B_a), .UR(UR_a), .UT(UT_a), .EOC(EOC_a),
    .KEY_CLICK_L(KC_a), .TRANS_DATA_L(TD_a), .CTRL_KEY_L(CK_a));

  // B: split speed, transmit 300 (S1=4), receive 9600 (S2=G), on-line, 8 bits,
  //    key click off, VT51 keyboard jumpers
  wire [6:0] DI_b; wire [4:0] B_b; wire UR_b, UT_b, EOC_b, KC_b, TD_b; tri1 CK_b;
  rut2 #(.S1(4), .S2(7), .S3(0), .S4(1), .W2(1), .W3(0), .W4(0)) ub (`RUT2_PORTS(b),
    .DI(DI_b), .B(B_b), .UR(UR_b), .UT(UT_b), .EOC(EOC_b),
    .KEY_CLICK_L(KC_b), .TRANS_DATA_L(TD_b), .CTRL_KEY_L(CK_b));

  // C: 110 baud both ways (S1=3 follows S2=B), local copy off, two stop bits
  wire [6:0] DI_c; wire [4:0] B_c; wire UR_c, UT_c, EOC_c, KC_c, TD_c, CK_c;
  rut2 #(.S1(3), .S2(2)) uc (`RUT2_PORTS(c), .DI(DI_c), .B(B_c), .UR(UR_c), .UT(UT_c),
    .EOC(EOC_c), .KEY_CLICK_L(KC_c), .TRANS_DATA_L(TD_c), .CTRL_KEY_L(CK_c));

  // D: S1=2 (local copy), S2=A (receive follows transmit... which follows S2):
  //    both clocks float high, as on the real switch
  wire [6:0] DI_d; wire [4:0] B_d; wire UR_d, UT_d, EOC_d, KC_d, TD_d, CK_d;
  rut2 #(.S1(2), .S2(1)) ud (`RUT2_PORTS(d), .DI(DI_d), .B(B_d), .UR(UR_d), .UT(UT_d),
    .EOC(EOC_d), .KEY_CLICK_L(KC_d), .TRANS_DATA_L(TD_d), .CTRL_KEY_L(CK_d));

  // ---- clock meters on the UART clock pins
  pmeter mxa (.sig(ua.xclk), .en(!INIT_H));
  pmeter mra (.sig(ua.rclk), .en(!INIT_H));
  pmeter mxb (.sig(ub.xclk), .en(!INIT_H));
  pmeter mrb (.sig(ub.rclk), .en(!INIT_H));
  pmeter mxc (.sig(uc.xclk), .en(!INIT_H));
  pmeter mrc (.sig(uc.rclk), .en(!INIT_H));

  task expect_rate(input [8*12-1:0] name, input real period_ns, input real baud);
    real want;
    begin
      want = 1.0e9 / (baud * 16.0);
      $display("  %-10s %12.1f ns  = %8.1f baud (want %8.1f)", name, period_ns,
               1.0e9 / period_ns / 16.0, baud);
      `CHECK(period_ns > want * 0.99 && period_ns < want * 1.01, name)
    end
  endtask

  task sel(input [1:0] s);
    begin {MUX_B, MUX_A} = s; #100; end
  endtask

  initial begin
    @(negedge INIT_H); #1000;

    // ---- UART stub idles
    `CHECK(UR_a === 1'b0 && UT_a === 1'b1 && EOC_a === 1'b1, "UART stub idle outputs")
    `CHECK(ua.serial_out === 1'b1, "UART stub SO marking")

    // ---- control pins of the UART
    `CHECK(ua.nb1_np === 1'b0 && ub.nb1_np === 1'b1, "S3: NB1/NP")
    `CHECK(ua.xd7 === 1'b1, "W5 out: bit 8 marking")
    `CHECK(ua.eps === 1'b1, "W6 out: even parity")
    `CHECK(ua.two_sb === 1'b0 && uc.two_sb === 1'b1, "S2 at B: two stop bits")
    `CHECK(KC_a === 1'bz && KC_b === 1'b0, "S4 key click")

    // ---- B register: loads DO on the falling edge of M2B
    DO = 7'h55; #100; M2B = 0; #100; M2B = 1; DO = 7'h2A; #200;
    `CHECK(B_a === 5'h15 && ua.bq === 7'h55, "B register loads DO on M2B")

    // ---- DI mux: 0 = misc, 1 = AC, 2 = B register, 3 = UART RD (stub: zeros)
    ac_drv = 7'h33; DSEL = 5'h0A; RUT3_B = 1; RUT3_C = 0; MODE1_L = 0;
    sel(2'd1); `CHECK(DI_a === 7'h33, "DI = AC when MUX = 1")
    sel(2'd2); `CHECK(DI_a === 7'h55, "DI = B register when MUX = 2")
    sel(2'd3); `CHECK(DI_a === 7'h00, "DI = UART data (stub) when MUX = 3")
    sel(2'd0); `CHECK(DI_a === {2'b10, 5'h0A}, "DI = mode bits + D..H when MUX = 0")
    RUT3_B = 0; RUT3_C = 1; #100;
    `CHECK(DI_a[6:5] === 2'b01, "mode bits follow RUT3-B/C with MODE 1 L low")
    // MODE 1 L high: gated by the W3 node (RUT1-CFF L on the VT61 strapping)
    MODE1_L = 1; #100;
    `CHECK(DI_a[5] === CFF_L, "MODE 1 L high: mode bit gated by CFF L (W3)")
    // VT51 strapping: gated by CTRL KEY L instead; open key line pulls high
    `CHECK(DI_b[5] === 1'b1, "VT51: mode bit gated by CTRL KEY L (open = high)")

    // ---- W4: CTRL KEY L joined to AC6 on the VT61 strapping
    ac_drv[6] = 1'b0; #100;
    `CHECK(CK_a === 1'b0, "W4 in: CTRL KEY L follows AC6")
    ac_drv[6] = 1'b1; #100;
    `CHECK(CK_a === 1'b1, "W4 in: CTRL KEY L follows AC6 (high)")
    `CHECK(CK_b === 1'b1, "W4 out: CTRL KEY L independent of AC6")

    // ---- serial routing (SO idles marking)
    // off-line (A): line receive ignored, SERIAL IN = SO; TRANS DATA L held high
    REC_DATA_H = 1; #100;
    `CHECK(ua.serial_in === 1'b1 && TD_a === 1'b1, "off-line: SI loops SO, no transmit")
    // on-line (B): SERIAL IN = ~REC DATA H; TRANS DATA L follows SO, break forces space
    `CHECK(ub.serial_in === 1'b0, "on-line: SI = ~REC DATA H (1)")
    REC_DATA_H = 0; #100;
    `CHECK(ub.serial_in === 1'b1, "on-line: SI = ~REC DATA H (0)")
    `CHECK(TD_b === 1'b1, "on-line: TRANS DATA L marking")
    BRK_KEY_L = 0; #100;
    `CHECK(TD_b === 1'b0, "BREAK key holds the line spacing")
    `CHECK(ub.serial_in === 1'b1, "on-line: break not looped back")
    `CHECK(ud.serial_in === 1'b0, "local copy: break looped back to SI")
    BRK_KEY_L = 1; #100;

    // ---- OFF LINE L (run-time off-line line, in parallel with S1 position 1)
    REC_DATA_H = 1; OFF_LINE_L = 0; #100;
    `CHECK(ub.serial_in === 1'b1 && TD_b === 1'b1, "OFF LINE L low: SI loops SO, no transmit")
    OFF_LINE_L = 1; #100;
    `CHECK(ub.serial_in === 1'b0, "OFF LINE L high: back on-line")
    REC_DATA_H = 0; #100;

    // ---- both switches on "the other one": no clock, both pins pulled high
    `CHECK(ud.xclk === 1'b1 && ud.rclk === 1'b1, "S1=2, S2=A: clocks float high")
  end

  initial begin
    #12_000_000;
    expect_rate("A xmit",  mxa.period, 600.0);
    expect_rate("A recv",  mra.period, 600.0);
    expect_rate("B xmit",  mxb.period, 300.0);
    expect_rate("B recv",  mrb.period, 9600.0);
    expect_rate("C xmit",  mxc.period, 19200.0 / 11 / 16);
    expect_rate("C recv",  mrc.period, 19200.0 / 11 / 16);
    `DONE("tb_rut2")
  end
endmodule

module pmeter (input wire sig, input wire en);
  real t0 = 0, t1 = 0, period = 0;
  integer n = 0;
  always @(posedge sig) if (en) begin
    if (n == 0) t0 = $realtime;
    t1 = $realtime;
    n = n + 1;
    if (n > 1) period = (t1 - t0) / (n - 1);
  end
endmodule
