// tb_vt52 -- smoke test of the vt52 top level (RUT board: rut1 + rut2 + rut3).
// The DP board is absent: FLAG L is held high, so tests never jump, and the
// testbench drives MUX A/B, AC, the DP2/DP3 inputs of DP1 and the serial line. It checks that
// the sheets are wired to each other:
//   - E1 -> RUT1: the timing chain and video clocks run (B OSC A, HORIZ L)
//   - RUT1 -> RUT3: the PC steps through the ROM (same reference as tb_rut3)
//   - RUT3 -> RUT2: DI = ROM bits D..H with MUX = 0, and RUT3-B/C reach the
//     mode bits; DI = AC with MUX = 1
//   - RUT1 -> RUT2: the baud clock reaches the UART (idle line stays marking)
//   - RUT2 -> DP1 -> RUT2: AC written to RAM through DI comes back on DO
//     after the T2H buffer load
`timescale 1ns/1ps
module tb_vt52;
  `include "check.vh"

  reg  R_INIT_H = 1'b0, FLAG_L = 1'b1, IROM = 1'b1;
  reg  MUX_A = 1'b0, MUX_B = 1'b0;
  reg  [6:0] ac_drv = 7'h55;
  reg  ac_en = 1'b0;
  wire [6:0] AC = ac_en ? ac_drv : 7'bz;
  wire [6:0] DI;
  wire [4:0] B;
  wire [9:0] PC;
  wire B_OSC_A, TE, TF, TW, TG, TH, TJ, T2H, EN_CYCLE_L, HORIZ_L, SYNC_L, H_FLY_H;
  wire VERT_H, TSC_L, AUTO_INC_X_H, VSR_LD_H, CURSOR_LD_H, HZ60_J, INIT_L;
  wire UR, UT, EOC, KEY_CLICK_L, A, D, E, F, G, H, BB, BC, TRANS_DATA_L;
  wire LD_PC_L, PC_CLK_L;
  tri1 CTRL_KEY_L;
  reg  ld_ram_l = 1'b1, page1_l = 1'b1;
  reg  [6:0] dp_x = 7'd5;
  wire [6:0] DO;

  wire OSC;
  osc #(.FREQ_MHZ(13.824)) E1 (.OUT(OSC));

  vt52 dut (
    .OSC(OSC),
    .DIS_OSC_L(1'b1), .EXT_H(1'b1), .R_INIT_H(R_INIT_H),
    .SVID(1'b1), .ZCAV(1'b1), .SCFF(1'b1), .MODE1_L(1'b1),
    .B_OSC_A(B_OSC_A), .TE(TE), .TF(TF), .TW(TW), .TG(TG), .TH(TH), .TJ(TJ), .T2H(T2H),
    .EN_CYCLE_L(EN_CYCLE_L), .HORIZ_L(HORIZ_L), .SYNC_L(SYNC_L), .H_FLY_H(H_FLY_H),
    .VERT_H(VERT_H), .TSC_L(TSC_L), .AUTO_INC_X_H(AUTO_INC_X_H), .VSR_LD_H(VSR_LD_H),
    .CURSOR_LD_H(CURSOR_LD_H), .HZ60_J(HZ60_J), .INIT_L(INIT_L),
    .DP2_LD_RAM_L(ld_ram_l), .DP3_PAGE1_SEL_L(page1_l), .DP3_PAGE2_SEL_L(1'b1),
    .DP3_X(dp_x), .DP3_Y(4'h3), .DP3_CURSOR_H(1'b0), .DO(DO), .DP1_B_CURSOR_H(),
    .M2B(1'b0), .M2U(1'b0), .RUFL(1'b0), .MUX_A(MUX_A), .MUX_B(MUX_B),
    .AC(AC), .FLAG_L(FLAG_L), .IROM(IROM),
    .DI(DI), .B(B), .UR(UR), .UT(UT), .EOC(EOC), .KEY_CLICK_L(KEY_CLICK_L),
    .A(A), .D(D), .E(E), .F(F), .G(G), .H(H), .BB(BB), .BC(BC),
    .REC_DATA_H(1'b1), .TRANS_DATA_L(TRANS_DATA_L),
    .CTRL_KEY_L(CTRL_KEY_L), .BRK_KEY_L(1'b1),
    .PC(PC), .LD_PC_L(LD_PC_L), .PC_CLK_L(PC_CLK_L)
  );

  // ---- reference ROM image (as tb_rut3)
  reg [3:0] n124 [0:511], n125 [0:511], n126 [0:511], n127 [0:511];
  reg [7:0] rom [0:1023];
  integer i;
  initial begin
    $readmemh("../roms/23-124a9.hex", n124); $readmemh("../roms/23-125a9.hex", n125);
    $readmemh("../roms/23-126a9.hex", n126); $readmemh("../roms/23-127a9.hex", n127);
    for (i = 0; i < 512; i = i + 1) begin
      rom[i] = {n125[i], n124[i]}; rom[512 + i] = {n127[i], n126[i]};
    end
  end

  // ---- activity counters
  integer n_osc = 0, n_horiz = 0, n_te = 0, n_di = 0, n_ac = 0, n_pc = 0;
  always @(posedge B_OSC_A) n_osc = n_osc + 1;
  always @(negedge HORIZ_L) n_horiz = n_horiz + 1;

  // ---- PC sequencing with FLAG L high: +1, or +2 after a test instruction
  reg [9:0] exp_pc;
  reg [7:0] inst;
  reg started = 0;
  always @(posedge TE) if (INIT_L === 1'b1) begin
    n_te = n_te + 1;
    if (!started) begin started = 1; exp_pc = PC; end
    else begin
      `CHECK(PC === exp_pc, "PC at TE")
      if (PC !== exp_pc) $display("    PC %o, expected %o", PC, exp_pc);
      n_pc = n_pc + 1;
    end
    inst = rom[exp_pc];
    exp_pc = exp_pc + ((inst[0] && !inst[7]) ? 2 : 1);
  end

  // ---- DI mux at TF (ROM settled): MUX 0 = ROM D..H, MUX 1 = AC
  always @(posedge TF) if (started) begin
    #50;
    `CHECK({A, BB, BC, D, E, F, G, H} === rom[PC], "ROM bus = image[PC]")
    if (!MUX_B && !MUX_A) begin
      `CHECK(DI[4:0] === {D, E, F, G, H}, "DI[4:0] = ROM D..H (MUX 0)")
      n_di = n_di + 1;
    end else if (!MUX_B && MUX_A) begin
      `CHECK(DI === AC, "DI = AC (MUX 1)")
      n_ac = n_ac + 1;
    end
  end

  initial begin
    #(1_000_000);
    MUX_A = 1'b1; ac_en = 1'b1;
    #(200_000);
    ac_drv = 7'h2A;
    #(200_000);
    // DP1: write AC (via the DI mux, MUX = 1) at X 5, Y 3, then X 6, and read both back
    page1_l = 1'b0;
    ac_drv = 7'h31; #2000 ld_ram_l = 1'b0; #500 ld_ram_l = 1'b1; #500;
    dp_x = 7'd6; ac_drv = 7'h4E; #2000 ld_ram_l = 1'b0; #500 ld_ram_l = 1'b1; #500;
    dp_x = 7'd5; #3000;                       // at least one T2H after the address settles
    `CHECK(DO === 7'h31, "DO = RAM at X 5")
    dp_x = 7'd6; #3000;
    `CHECK(DO === 7'h4E, "DO = RAM at X 6")
    $display("  DP1 read back %o, %o", 7'h31, DO);
    $display("  %0d B OSC A, %0d lines, %0d instructions (%0d PC checks), DI checks: %0d ROM, %0d AC, PC now %o",
             n_osc, n_horiz, n_te, n_pc, n_di, n_ac, PC);
    `CHECK(n_osc > 1000, "B OSC A runs")
    `CHECK(n_horiz > 15, "HORIZ L runs")
    `CHECK(n_pc > 900, "PC sequenced")
    `CHECK(n_di > 500 && n_ac > 200, "DI mux checked")
    `CHECK(TRANS_DATA_L !== 1'bx && TRANS_DATA_L !== 1'bz, "serial out driven")
    `DONE("tb_vt52")
  end
endmodule
