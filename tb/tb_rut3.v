// tb_rut3 -- RUT3 (microcode ROM + PC) driven by a real RUT1 sheet.
// The DP board is absent, so the jump condition FLAG L is held constant:
// run 1 never jumps (FLAG L high), run 2 takes every jump (FLAG L low).
// A reference model of the VT52 sequencer (as in MAME's vt50.cpp) predicts
// the PC at the start of every instruction from the real ROM images.
`timescale 1ns/1ps
module tb_rut3;
  `include "check.vh"

  wire OSC;
  osc #(.FREQ_MHZ(13.824)) E1 (.OUT(OSC));
  wire TE, TF, TW, TG, TH, TJ, INIT_H, INIT_L, BINIT_L, EN_CYCLE_L;
  reg  R_INIT_H = 1'b0;
  rut1 r1 (.OSC(OSC), .DIS_OSC_L(1'b1), .EXT_H(1'b1), .R_INIT_H(R_INIT_H),
    .SVID(1'b1), .ZCAV(1'b1), .SCFF(1'b1),
    .TE(TE), .TF(TF), .TW(TW), .TG(TG), .TH(TH), .TJ(TJ), .EN_CYCLE_L(EN_CYCLE_L),
    .INIT_H(INIT_H), .INIT_L(INIT_L), .BINIT_L(BINIT_L));

  reg  FLAG_L = 1'b1, IROM = 1'b1;
  wire A, D, E, F, G, H, BB, BC, RUT3_B, RUT3_C, LD_PC_L, PC_CLK_L;
  wire [9:0] PC;
  rut3 r3 (.RUT1_TE(TE), .RUT1_TW(TW), .RUT1_TH(TH), .RUT1_TJ(TJ),
    .RUT1_INIT_L(INIT_L), .RUT1_BINIT_L(BINIT_L), .FLAG_L(FLAG_L), .IROM(IROM),
    .A(A), .D(D), .E(E), .F(F), .G(G), .H(H), .BB(BB), .BC(BC),
    .RUT3_B(RUT3_B), .RUT3_C(RUT3_C), .PC(PC), .LD_PC_L(LD_PC_L), .PC_CLK_L(PC_CLK_L));

  // ---- reference ROM image: byte = {125A9/127A9 nibble, 124A9/126A9 nibble}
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

  // ---- reference sequencer, stepped once per instruction (at each TE)
  reg  [9:0] exp_pc;
  reg  [1:0] exp_page;
  reg  [7:0] inst;
  reg        started = 0, test;
  integer    ninst = 0, njump = 0, nskip = 0;

  // ROM data on the bus must match the image at the current PC
  always @(posedge TF) if (started)
    `CHECK({A, RUT3_B, RUT3_C, D, E, F, G, H} === rom[PC], "ROM bus = image[PC]")

  task step;
    begin
      inst = rom[exp_pc];
      test = inst[0] && !inst[7];
      // TH: increment, carrying into the page counter at xx377
      if (exp_pc[7:0] == 8'hFF) exp_page = exp_page + 1;
      exp_pc = exp_pc + 1;
      // TJ (only when testing): load page:dest, or increment without page carry
      if (test) begin
        if (!FLAG_L) begin exp_pc = {exp_page, rom[exp_pc]}; njump = njump + 1; end
        else         begin exp_pc = exp_pc + 1;              nskip = nskip + 1; end
      end
      ninst = ninst + 1;
    end
  endtask

  always @(posedge TE) if (!INIT_H) begin
    if (!started) begin
      // The first TH after B INIT releases may come before the first TE,
      // so the sequence starts at PC 0 or 1.
      `CHECK(PC === 10'd0 || PC === 10'd1, "PC starts at 0 after reset")
      started = 1; exp_pc = PC; exp_page = 0;
    end else begin
      `CHECK(PC === exp_pc, "PC at TE")
      if (PC !== exp_pc) $display("    PC %o, expected %o (after %0d instructions)", PC, exp_pc, ninst);
    end
    step;
  end

  initial begin
    // run 1: FLAG L high, no jumps
    #(2_000_000);
    $display("  run 1 (FLAG L high): %0d instructions, %0d tests skipped, PC now %o",
             ninst, nskip, PC);
    `CHECK(ninst > 1000 && nskip > 10, "run 1 executed tests")
    // run 2: reset, FLAG L low, every test jumps
    R_INIT_H = 1'b1; FLAG_L = 1'b0; started = 0; ninst = 0; njump = 0; nskip = 0;
    #5000; R_INIT_H = 1'b0;
    #(2_000_000);
    $display("  run 2 (FLAG L low):  %0d instructions, %0d jumps taken, PC now %o",
             ninst, njump, PC);
    `CHECK(ninst > 1000 && njump > 10, "run 2 took jumps")
    `CHECK(BB === RUT3_B && BC === RUT3_C, "BB/BC buffers")
    `DONE("tb_rut3")
  end
endmodule
