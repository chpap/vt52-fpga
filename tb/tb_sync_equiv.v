`timescale 1ns/1ps
// Runs each asynchronous model next to its synchronous twin with the same random pin
// stimulus (pins change every 200 ns, system clock 100 MHz) and compares the outputs
// once both have settled.
module tb_sync_equiv;
`include "check.vh"
  reg clk = 0; always #5 clk = ~clk;
  reg [31:0] r = 0;           // random pin vector
  reg [31:0] seed = 32'h5EED;

  // 7474
  wire [3:0] a74, s74;
  sn7474 a_74 (.D1(r[0]),.CLK1(r[1]),.PRE1_N(r[3]|r[4]),.CLR1_N(r[5]|r[9]),
               .D2(r[6]),.CLK2(r[7]),.PRE2_N(1'b1),.CLR2_N(r[9]|r[10]|r[11]),
               .Q1(a74[0]),.Q1_N(a74[1]),.Q2(a74[2]),.Q2_N(a74[3]));
  sn7474_sync s_74 (.CLK(clk),.D1(r[0]),.CLK1(r[1]),.PRE1_N(r[3]|r[4]),.CLR1_N(r[5]|r[9]),
               .D2(r[6]),.CLK2(r[7]),.PRE2_N(1'b1),.CLR2_N(r[9]|r[10]|r[11]),
               .Q1(s74[0]),.Q1_N(s74[1]),.Q2(s74[2]),.Q2_N(s74[3]));
  // 7490 and 7493 in their usual cascade (QA -> CKB)
  wire [3:0] a90, s90, a93, s93; wire r0 = &r[13:11], r9 = &r[16:14];
  sn7490 a_90 (.CKA_N(r[17]),.CKB_N(a90[0]),.R01(r0),.R02(1'b1),.R91(r9),.R92(1'b1),.QA(a90[0]),.QB(a90[1]),.QC(a90[2]),.QD(a90[3]));
  sn7490_sync s_90 (.CLK(clk),.CKA_N(r[17]),.CKB_N(s90[0]),.R01(r0),.R02(1'b1),.R91(r9),.R92(1'b1),.QA(s90[0]),.QB(s90[1]),.QC(s90[2]),.QD(s90[3]));
  sn7493 a_93 (.CKA_N(r[17]),.CKB_N(a93[0]),.R01(r0),.R02(1'b1),.QA(a93[0]),.QB(a93[1]),.QC(a93[2]),.QD(a93[3]));
  sn7493_sync s_93 (.CLK(clk),.CKA_N(r[17]),.CKB_N(s93[0]),.R01(r0),.R02(1'b1),.QA(s93[0]),.QB(s93[1]),.QC(s93[2]),.QD(s93[3]));
  // 74161
  wire [4:0] a161, s161;
  sn74161 a_161 (.CLK(r[18]),.CLR_N(|r[13:11]),.LOAD_N(|r[22:20]),.ENP(r[23]|r[24]),.ENT(r[25]|r[24]),
                 .A(r[26]),.B(r[27]),.C(r[28]),.D(r[29]),.QA(a161[0]),.QB(a161[1]),.QC(a161[2]),.QD(a161[3]),.RCO(a161[4]));
  sn74161_sync s_161 (.CLK(clk),.CK(r[18]),.CLR_N(|r[13:11]),.LOAD_N(|r[22:20]),.ENP(r[23]|r[24]),.ENT(r[25]|r[24]),
                 .A(r[26]),.B(r[27]),.C(r[28]),.D(r[29]),.QA(s161[0]),.QB(s161[1]),.QC(s161[2]),.QD(s161[3]),.RCO(s161[4]));
  // 74164
  wire [7:0] a164, s164;
  sn74164 a_164 (.A(r[0]),.B(r[6]|r[9]),.CLK(r[18]),.CLR_N(|r[13:11]),
                 .QA(a164[0]),.QB(a164[1]),.QC(a164[2]),.QD(a164[3]),.QE(a164[4]),.QF(a164[5]),.QG(a164[6]),.QH(a164[7]));
  sn74164_sync s_164 (.CLK(clk),.A(r[0]),.B(r[6]|r[9]),.CK(r[18]),.CLR_N(|r[13:11]),
                 .QA(s164[0]),.QB(s164[1]),.QC(s164[2]),.QD(s164[3]),.QE(s164[4]),.QF(s164[5]),.QG(s164[6]),.QH(s164[7]));
  // 74175
  wire [7:0] a175, s175;
  sn74175 a_175 (.D(r[29:26]),.CLK(r[19]),.CLR_N(|r[13:11]),.Q(a175[3:0]),.Q_N(a175[7:4]));
  sn74175_sync s_175 (.CLK(clk),.D(r[29:26]),.CK(r[19]),.CLR_N(|r[13:11]),.Q(s175[3:0]),.Q_N(s175[7:4]));
  // 74193: UP and DOWN pulse from mostly-high pins so both directions get exercised
  wire [5:0] a193, s193; wire up = |r[2:1], dn = |r[8:7];
  sn74193 a_193 (.UP(up),.DOWN(dn),.LOAD_N(|r[22:20]),.CLR(&r[16:14]),.A(r[26]),.B(r[27]),.C(r[28]),.D(r[29]),
                 .QA(a193[0]),.QB(a193[1]),.QC(a193[2]),.QD(a193[3]),.CO_N(a193[4]),.BO_N(a193[5]));
  sn74193_sync s_193 (.CLK(clk),.UP(up),.DOWN(dn),.LOAD_N(|r[22:20]),.CLR(&r[16:14]),.A(r[26]),.B(r[27]),.C(r[28]),.D(r[29]),
                 .QA(s193[0]),.QB(s193[1]),.QC(s193[2]),.QD(s193[3]),.CO_N(s193[4]),.BO_N(s193[5]));
  // 7495
  wire [3:0] a95, s95;
  sn7495 a_95 (.SER(r[0]),.A(r[26]),.B(r[27]),.C(r[28]),.D(r[29]),.MODE(r[30]),.CLK1_N(r[19]),.CLK2_N(r[31]),
               .QA(a95[0]),.QB(a95[1]),.QC(a95[2]),.QD(a95[3]));
  sn7495_sync s_95 (.CLK(clk),.SER(r[0]),.A(r[26]),.B(r[27]),.C(r[28]),.D(r[29]),.MODE(r[30]),.CLK1_N(r[19]),.CLK2_N(r[31]),
               .QA(s95[0]),.QB(s95[1]),.QC(s95[2]),.QD(s95[3]));
  // 2102 (write pulses 200 ns wide; compare reads)
  wire a2102, s2102;
  wire [9:0] ra = {r[31:30], r[29:26], r[3:0]};
  // CE and R/W change in the second phase, after the address and data are stable.
  reg [2:0] w = 3'b111;
  i2102 #(.TACC(100)) a_2102 (.A(ra),.CE_N(w[0]&w[1]),.RW_N(w[2]),.DIN(r[0]),.DOUT(a2102));
  i2102_sync s_2102 (.CLK(clk),.A(ra),.CE_N(w[0]&w[1]),.RW_N(w[2]),.DIN(r[0]),.DOUT(s2102));

  integer i;
  reg [31:0] nxt;
  // pins used as clocks: 7474 CLK1/CLK2 (1,7), 7490/93 CKA (17), 74161/164 CLK (18),
  // 74175/7495 CLK1 (19), 7495 CLK2 (31), 74193 UP/DOWN (1,2,7,8)
  localparam [31:0] CLKMASK = (1<<1)|(1<<2)|(1<<7)|(1<<8)|(1<<17)|(1<<18)|(1<<19)|(1<<31);
  initial begin
    // start from a known state: assert the clears
    // power-up: hold the 7490/7493 reset (R0) and the 7474 clears; everything else low
    r = 32'h0000_3800; #400;
    for (i = 0; i < 20000; i = i + 1) begin
      // Data pins change first and clock pins 60 ns later, so every clock edge sees
      // stable data (setup time), as on a real board.
      nxt = $random(seed);
      // the 74193 must not see UP and DOWN edges at the same time: keep one pair still
      if (nxt[0]) nxt[8:7] = r[8:7]; else nxt[2:1] = r[2:1];
      // hold the parallel data steady while a LOAD is active or being released (hold time)
      if (!(|r[22:20]) || !(|nxt[22:20])) nxt[29:26] = r[29:26];
      r = (r & CLKMASK) | (nxt & ~CLKMASK); #60;
      r = (r & ~CLKMASK) | (nxt & CLKMASK); w = $random(seed); #80;
      w[2] = 1'b1; #130;  // end any write, then let the read access time pass
      if (a74 !== s74)   begin `CHECK(0, "7474") $display("  a=%b s=%b r=%b", a74, s74, r[10:0]); end
      if (a90 !== s90)   begin `CHECK(0, "7490") $display("  a=%b s=%b r0=%b r9=%b", a90, s90, r0, r9); end
      if (a93 !== s93)   begin `CHECK(0, "7493")  end
      if (a161 !== s161) begin `CHECK(0, "74161") end
      if (a164 !== s164) begin `CHECK(0, "74164") end
      if (a175 !== s175) begin `CHECK(0, "74175") end
      if (a193 !== s193) begin `CHECK(0, "74193") $display("  a=%b s=%b up=%b dn=%b ld=%b clr=%b d=%b", a193, s193, up, dn, |r[22:20], &r[16:14], r[29:26]); end
      if (a95 !== s95)   begin `CHECK(0, "7495")  end
      if (a2102 !== s2102) begin `CHECK(0, "2102") $display("  a=%b s=%b A=%h w=%b", a2102, s2102, ra, w); end
      #10;
      if (errors > 20) i = 1 << 30;
    end
    `DONE("tb_sync_equiv")
  end
endmodule
