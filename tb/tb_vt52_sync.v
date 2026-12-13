// tb_vt52_sync -- the synchronous top level (vt52_sync, one 27.648 MHz clock)
// against the asynchronous one (vt52, per-chip clocks), side by side with the
// same inputs. The two run on different clocks, so the test compares what
// happens, in order, rather than cycle by cycle:
//   - the PC at every instruction (TE), and the ROM bits and DI bus with it
//   - the number of scan lines, and the 9600 and 110 baud clock periods
// tb_vt52_sync_jump.v runs the same test with FLAG L low (every test jumps).
`ifndef FLAG_INIT
`define FLAG_INIT 1'b1
`define TB_NAME "tb_vt52_sync"
`endif
`timescale 1ns/1ps
module tb_vt52_sync;
  `include "check.vh"

  wire OSC;
  osc #(.FREQ_MHZ(13.824)) E1 (.OUT(OSC));
  reg CLK = 1'b0;
  always #(500.0 / 27.648) CLK = ~CLK;

  // ---- shared inputs
  reg FLAG_L = `FLAG_INIT, MUX_A = 1'b0;
  reg ld_ram_l = 1'b1, page1_l = 1'b0;
  reg [6:0] dp_x = 0;
  reg [3:0] dp_y = 0;
  wire [6:0] a_do, s_do;
  reg  [6:0] ac_val = 7'h7F;
  wire [6:0] a_ac = ac_val;                // DP side of the AC bus

  // ---- async reference
  wire [9:0] a_pc;  wire [6:0] a_di;  wire [7:0] a_rom;
  wire a_te, a_horiz, a_b9600_dummy;
  vt52 A (
    .OSC(OSC), .DIS_OSC_L(1'b1), .EXT_H(1'b1), .R_INIT_H(1'b0),
    .SVID(1'b1), .ZCAV(1'b1), .SCFF(1'b1), .MODE1_L(1'b1),
    .TE(a_te), .HORIZ_L(a_horiz),
    .DP2_LD_RAM_L(ld_ram_l), .DP3_PAGE1_SEL_L(page1_l), .DP3_PAGE2_SEL_L(1'b1),
    .DP3_X(dp_x), .DP3_Y(dp_y), .DP3_CURSOR_H(1'b0), .DP1_B_CURSOR_H(),
    .M2B(1'b0), .M2U(1'b0), .RUFL(1'b0), .MUX_A(MUX_A), .MUX_B(1'b0),
    .AC(a_ac), .FLAG_L(FLAG_L), .IROM(1'b1), .DI(a_di), .DO(a_do),
    .A(a_rom[7]), .BB(a_rom[6]), .BC(a_rom[5]), .D(a_rom[4]), .E(a_rom[3]),
    .F(a_rom[2]), .G(a_rom[1]), .H(a_rom[0]),
    .REC_DATA_H(1'b1), .CTRL_KEY_L(), .BRK_KEY_L(1'b1), .PC(a_pc)
  );

  // ---- sync version
  wire [9:0] s_pc;  wire [6:0] s_di;  wire [7:0] s_rom;
  wire s_te, s_horiz;
  vt52_sync S (
    .CLK(CLK), .DIS_OSC_L(1'b1), .EXT_H(1'b1), .R_INIT_H(1'b0),
    .SVID(1'b1), .ZCAV(1'b1), .SCFF(1'b1), .MODE1_L(1'b1),
    .TE(s_te), .HORIZ_L(s_horiz),
    .DP2_LD_RAM_L(ld_ram_l), .DP3_PAGE1_SEL_L(page1_l), .DP3_PAGE2_SEL_L(1'b1),
    .DP3_X(dp_x), .DP3_Y(dp_y), .DP3_CURSOR_H(1'b0), .DP1_B_CURSOR_H(),
    .M2B(1'b0), .M2U(1'b0), .RUFL(1'b0), .MUX_A(MUX_A), .MUX_B(1'b0),
    .AC(ac_val), .FLAG_L(FLAG_L), .IROM(1'b1), .DI(s_di), .DO(s_do),
    .A(s_rom[7]), .BB(s_rom[6]), .BC(s_rom[5]), .D(s_rom[4]), .E(s_rom[3]),
    .F(s_rom[2]), .G(s_rom[1]), .H(s_rom[0]),
    .REC_DATA_H(1'b1), .CTRL_KEY_L(1'b1), .BRK_KEY_L(1'b1), .PC(s_pc)
  );

  // ---- DP1: in step with the machine, as DP2/DP3 would be. Every 4th T2H
  // fall moves X/Y and the AC value; once the DI mux reads AC (second half),
  // every other move also writes. DO is compared at the T2H loads that read an
  // address set one T2H earlier (the 2102 needs 500 ns).
  integer k = 0, ndo = 0, ndo_bad = 0, ndo_data = 0;
  reg settled = 0;
  always @(negedge A.T2H) begin
    #300;
    if (settled && A.INIT_L === 1'b1) begin
      ndo = ndo + 1;
      if (a_do !== 7'h7F && a_do !== 7'h00) ndo_data = ndo_data + 1;
      if (a_do !== s_do) begin
        ndo_bad = ndo_bad + 1;
        if (ndo_bad <= 5) $display("    DO at %0t: async %o sync %o", $time, a_do, s_do);
      end
    end
    k = k + 1;
    settled = (k % 4 != 0);
    if (k % 4 == 0) begin
      dp_x = (dp_x + 7) % 80; if (dp_x < 7) dp_y = dp_y + 1;
      ac_val = $random;
      if (MUX_A && k % 8 == 0) begin #100 ld_ram_l = 0; #300 ld_ram_l = 1; end
    end
  end

  // ---- baud clocks (internal nets)
  wire a_b9600 = A.b9600, s_b9600 = S.b9600, a_b110 = A.b110, s_b110 = S.b110;
  realtime ta96 = 0, ts96 = 0, ta110 = 0, ts110 = 0;
  real pa96 = 0, ps96 = 0, pa110 = 0, ps110 = 0;
  always @(posedge a_b9600) begin if (ta96 > 0) pa96 = $realtime - ta96; ta96 = $realtime; end
  always @(posedge s_b9600) begin if (ts96 > 0) ps96 = $realtime - ts96; ts96 = $realtime; end
  always @(posedge a_b110)  begin if (ta110 > 0) pa110 = $realtime - ta110; ta110 = $realtime; end
  always @(posedge s_b110)  begin if (ts110 > 0) ps110 = $realtime - ts110; ts110 = $realtime; end

  // ---- instruction streams: record (PC, ROM, DI) a little after each TE
  localparam N = 4096;
  reg [24:0] la [0:N-1], ls [0:N-1];
  integer na = 0, ns = 0, nh_a = 0, nh_s = 0;
  always @(posedge a_te) #200 if (A.INIT_L === 1'b1 && na < N) begin la[na] = {a_pc, a_rom, a_di}; na = na + 1; end
  always @(posedge s_te) #200 if (S.INIT_L === 1'b1 && ns < N) begin ls[ns] = {s_pc, s_rom, s_di}; ns = ns + 1; end
  always @(negedge a_horiz) nh_a = nh_a + 1;
  always @(negedge s_horiz) nh_s = nh_s + 1;

  integer i, off, best, bad, nmis;
  initial begin
    #(1_000_000) MUX_A = 1'b1;               // DI = AC from here on
    #(1_000_000);
    // The two resets end at slightly different times: line the streams up on
    // their first matching PC, then compare entry by entry.
    best = -1;
    for (off = -2; off <= 2 && best < 0; off = off + 1)
      if (la[2 + off][24:15] === ls[2][24:15] && la[3 + off][24:15] === ls[3][24:15]) best = off;
    `CHECK(best >= -2, "instruction streams line up")
    nmis = 0;
    for (i = 2; i < ns - 2 && i + best < na; i = i + 1) begin
      bad = (la[i + best][24:7] !== ls[i][24:7]);             // PC and ROM
      // DI: the async board has AC floating (pulled up on the DP side: x here)
      if (!bad && la[i + best][6:0] !== 7'bx && ^la[i + best][6:0] !== 1'bx)
        bad = (la[i + best][6:0] !== ls[i][6:0]);
      if (bad) begin
        nmis = nmis + 1;
        if (nmis <= 5) $display("    #%0d: async PC %o rom %h di %h | sync PC %o rom %h di %h", i,
          la[i+best][24:15], la[i+best][14:7], la[i+best][6:0], ls[i][24:15], ls[i][14:7], ls[i][6:0]);
      end
    end
    $display("  FLAG L %b: %0d / %0d instructions compared (offset %0d), %0d mismatches, PC now %o", FLAG_L, i - 2, ns, best, nmis, s_pc);
    $display("  lines %0d / %0d, 9600 period %.1f / %.1f ns, 110 period %.0f / %.0f ns",
             nh_a, nh_s, pa96, ps96, pa110, ps110);
    `CHECK(ns > 1400 && nmis == 0, "PC, ROM and DI streams match")
    $display("  DO compared at %0d T2H loads (%0d with written data), %0d mismatches", ndo, ndo_data, ndo_bad);
    `CHECK(ndo > 1000 && ndo_data > 100 && ndo_bad == 0, "DO matches")
    `CHECK(nh_s >= nh_a - 1 && nh_s <= nh_a + 1, "same number of scan lines")
    `CHECK(ps96 > pa96 * 0.97 && ps96 < pa96 * 1.03, "9600 baud period")
    `CHECK(ps110 > pa110 * 0.97 && ps110 < pa110 * 1.03, "110 baud period")
    `DONE(`TB_NAME)
  end
endmodule
