`timescale 1ns/1ps
// Counters and shift registers, each driven only through its own pins:
// 7490, 7493, 74161, 74193, 74164, 7495, 74175, 7474.
module tb_counters;
`include "check.vh"
  // ---- 7493 as a /16 ripple counter (QA -> CKB) ----
  reg ck = 1, r0 = 0;
  wire qa, qb, qc, qd;
  sn7493 u93 (.CKA_N(ck), .CKB_N(qa), .R01(r0), .R02(r0), .QA(qa), .QB(qb), .QC(qc), .QD(qd));
  // ---- 7490 as BCD (QA -> CKB) ----
  wire pa, pb, pc, pd; reg r9 = 0;
  sn7490 u90 (.CKA_N(ck), .CKB_N(pa), .R01(r0), .R02(r0), .R91(r9), .R92(r9), .QA(pa), .QB(pb), .QC(pc), .QD(pd));
  // ---- 74161 ----
  reg clk = 0, clr_n = 1, ld_n = 1, enp = 1, ent = 1; reg [3:0] d = 4'd0;
  wire [3:0] q161; wire rco;
  sn74161 u161 (.CLK(clk), .CLR_N(clr_n), .LOAD_N(ld_n), .ENP(enp), .ENT(ent),
                .A(d[0]), .B(d[1]), .C(d[2]), .D(d[3]),
                .QA(q161[0]), .QB(q161[1]), .QC(q161[2]), .QD(q161[3]), .RCO(rco));
  // ---- 74193 ----
  reg up = 1, dn = 1, ld193_n = 1, clr193 = 0;
  wire [3:0] q193; wire co_n, bo_n;
  sn74193 u193 (.UP(up), .DOWN(dn), .LOAD_N(ld193_n), .CLR(clr193), .A(d[0]), .B(d[1]), .C(d[2]), .D(d[3]),
                .QA(q193[0]), .QB(q193[1]), .QC(q193[2]), .QD(q193[3]), .CO_N(co_n), .BO_N(bo_n));
  // ---- 74164 ----
  reg sa = 0; wire [7:0] q164;
  sn74164 u164 (.A(sa), .B(1'b1), .CLK(clk), .CLR_N(clr_n),
                .QA(q164[0]), .QB(q164[1]), .QC(q164[2]), .QD(q164[3]),
                .QE(q164[4]), .QF(q164[5]), .QG(q164[6]), .QH(q164[7]));
  // ---- 7495 ----
  reg mode = 0, c1 = 1, c2 = 1, ser = 0; wire [3:0] q95;
  sn7495 u95 (.SER(ser), .A(d[0]), .B(d[1]), .C(d[2]), .D(d[3]), .MODE(mode), .CLK1_N(c1), .CLK2_N(c2),
              .QA(q95[0]), .QB(q95[1]), .QC(q95[2]), .QD(q95[3]));
  // ---- 74175 ----
  wire [4:1] q175, q175n;
  sn74175 u175 (.D(d), .CLK(clk), .CLR_N(clr_n), .Q(q175), .Q_N(q175n));
  // ---- 7474 as a toggle (Q_ -> D) ----
  wire t1, t1n; reg pre_n = 1;
  sn7474 u74 (.D1(t1n), .CLK1(clk), .PRE1_N(pre_n), .CLR1_N(clr_n), .Q1(t1), .Q1_N(t1n),
              .D2(1'b0), .CLK2(1'b0), .PRE2_N(1'b1), .CLR2_N(1'b1), .Q2(), .Q2_N());

  integer i, n;
  task pulse_ck; begin ck = 0; #200; ck = 1; #200; end endtask
  task pulse_clk; begin clk = 1; #200; clk = 0; #200; end endtask
  initial begin
    // reset everything
    r0 = 1; clr_n = 0; clr193 = 1; #200; r0 = 0; clr_n = 1; clr193 = 0; #200;
    `CHECK({qd,qc,qb,qa} == 0 && {pd,pc,pb,pa} == 0 && q161 == 0 && q193 == 0 && q164 == 0, "reset")
    for (i = 1; i <= 40; i = i + 1) begin
      pulse_ck;
      `CHECK({qd,qc,qb,qa} == (i % 16), "7493 ripple count")
      `CHECK({pd,pc,pb,pa} == (i % 10), "7490 BCD count")
    end
    r9 = 1; #100; r9 = 0; #100;
    `CHECK({pd,pc,pb,pa} == 9, "7490 set-to-9")
    // ripple: right after the 15 -> 0 edge the 7493 passes through intermediate states
    r0 = 1; #100; r0 = 0; #10; for (i = 0; i < 15; i = i + 1) pulse_ck;
    ck = 0; #(17); `CHECK({qd,qc,qb,qa} == 4'b1110, "7493 ripple intermediate state after one stage delay")
    #300; ck = 1; #100; `CHECK({qd,qc,qb,qa} == 0, "7493 settled")

    // 74161: count, RCO, sync load, async clear, enable
    for (i = 1; i <= 15; i = i + 1) begin pulse_clk; `CHECK(q161 == i, "74161 count") end
    `CHECK(rco == 1, "74161 RCO at 15")
    ent = 0; #50; `CHECK(rco == 0, "74161 RCO gated by ENT") pulse_clk; `CHECK(q161 == 15, "74161 hold") ent = 1;
    d = 4'd9; ld_n = 0; #50; `CHECK(q161 == 15, "74161 load is synchronous") pulse_clk; ld_n = 1;
    `CHECK(q161 == 9, "74161 load")
    clr_n = 0; #50; `CHECK(q161 == 0, "74161 async clear") clr_n = 1;

    // 74193: up, down, carry/borrow, async load, clear
    for (i = 1; i <= 15; i = i + 1) begin up = 0; #100; up = 1; #100; end
    `CHECK(q193 == 15, "74193 count up")
    up = 0; #50; `CHECK(co_n == 0, "74193 CO low while UP low at 15") up = 1; #100;
    `CHECK(q193 == 0 && co_n == 1, "74193 wraps to 0")
    dn = 0; #50; `CHECK(bo_n == 0, "74193 BO low while DOWN low at 0") dn = 1; #100;
    `CHECK(q193 == 15, "74193 count down wraps")
    d = 4'd5; ld193_n = 0; #50; `CHECK(q193 == 5, "74193 async load")
    d = 4'd6; #50; `CHECK(q193 == 6, "74193 load is transparent while LOAD low")
    ld193_n = 1; up = 0; #100; up = 1; #100; `CHECK(q193 == 7, "74193 count after load")
    clr193 = 1; #50; `CHECK(q193 == 0, "74193 clear") clr193 = 0;

    // 74164: shift a pattern in
    for (i = 0; i < 8; i = i + 1) begin sa = (8'b1011_0010 >> (7 - i)) & 1; pulse_clk; end
    `CHECK(q164 == 8'b1011_0010, "74164 shift (first bit in ends up in QH)")

    // 7495: parallel load on CLK2 falling, then shift right on CLK1 falling
    d = 4'b1010; mode = 1; #20; c2 = 0; #100; c2 = 1; #100;
    `CHECK(q95 == 4'b1010, "7495 parallel load")
    mode = 0; ser = 1; #20; c1 = 0; #100; c1 = 1; #100;
    `CHECK(q95 == 4'b0101, "7495 shift right (QA<=SER, QB<=QA...)")
    c2 = 0; #100; c2 = 1; #100;
    `CHECK(q95 == 4'b0101, "7495 CLK2 ignored in shift mode")

    // 74175 and 7474 toggle
    d = 4'b0110; pulse_clk; `CHECK(q175 == 4'b0110 && q175n == 4'b1001, "74175 latch")
    clr_n = 0; #50; `CHECK(q175 == 0 && t1 == 0, "74175/7474 clear") clr_n = 1; #50;
    pulse_clk; `CHECK(t1 == 1, "7474 toggle 1") pulse_clk; `CHECK(t1 == 0, "7474 toggle 2")
    pre_n = 0; #50; `CHECK(t1 == 1, "7474 preset") clr_n = 0; #50;
    `CHECK(t1 == 1 && t1n == 1, "7474 PRE and CLR both low") pre_n = 1; clr_n = 1;
    `DONE("tb_counters")
  end
endmodule
