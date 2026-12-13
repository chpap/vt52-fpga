`timescale 1ns/1ps
// Exhaustive checks of the combinational MSI parts: 7442, 7485, 74150, 74151, 74153,
// 74155, 74157 and the 8242 (with a pull-up on the wired-AND outputs).
module tb_msi_comb;
`include "check.vh"
  reg [3:0] a, b; reg [2:0] casc; reg [15:0] e; reg g, s;
  wire [9:0] y42; wire gt, eq, lt, w150, y151, w151, y153a, y153b; wire [3:0] y155a, y155b; wire [4:1] y157;
  wire eq8242;
  sn7442  u42  (.A(a[0]),.B(a[1]),.C(a[2]),.D(a[3]),.Y_N(y42));
  sn7485  u85  (.A(a),.B(b),.IAGTB(casc[2]),.IAEQB(casc[1]),.IALTB(casc[0]),.AGTB(gt),.AEQB(eq),.ALTB(lt));
  sn74150 u150 (.E(e),.A(a[0]),.B(a[1]),.C(a[2]),.D(a[3]),.G_N(g),.W(w150));
  sn74151 u151 (.D(e[7:0]),.A(a[0]),.B(a[1]),.C(a[2]),.G_N(g),.Y(y151),.W(w151));
  sn74153 u153 (.C1(e[3:0]),.C2(e[7:4]),.A(a[0]),.B(a[1]),.G1_N(g),.G2_N(1'b0),.Y1(y153a),.Y2(y153b));
  sn74155 u155 (.A(a[0]),.B(a[1]),.C1(a[2]),.G1_N(g),.C2_N(a[2]),.G2_N(g),.Y1_N(y155a),.Y2_N(y155b));
  sn74157 u157 (.A(a),.B(b),.S(s),.G_N(g),.Y(y157));
  dm8242  u8242(.A(a),.B(b),.Y({eq8242,eq8242,eq8242,eq8242}));
  pullup (eq8242);
  integer i, j, k;
  reg rgt, req, rlt;
  initial begin
    for (i = 0; i < 16; i = i + 1)
      for (j = 0; j < 16; j = j + 1)
        for (k = 0; k < 8; k = k + 1) begin
          a = i; b = j; casc = k; e = {i[3:0], j[3:0], i[3:0] ^ j[3:0], 4'b1010} ^ {16{k[0]}};
          g = k[1]; s = k[2]; #100;
          `CHECK(y42 == (i < 10 ? ~(10'd1 << i) : 10'h3FF), "7442")
          rgt = (i > j) | (i == j & !casc[1] & !casc[0]);
          rlt = (i < j) | (i == j & !casc[1] & !casc[2]);
          req = (i == j) & casc[1];
          `CHECK(gt == rgt && lt == rlt && eq == req, "7485")
          `CHECK(w150 == (g ? 1'b1 : ~e[i]), "74150")
          `CHECK(y151 == (g ? 1'b0 : e[i[2:0]]) && w151 == ~y151, "74151")
          `CHECK(y153a == (g ? 1'b0 : e[i[1:0]]) && y153b == e[4 + i[1:0]], "74153")
          `CHECK(y155a == ((!g && a[2])  ? ~(4'd1 << i[1:0]) : 4'hF), "74155 section 1")
          `CHECK(y155b == ((!g && !a[2]) ? ~(4'd1 << i[1:0]) : 4'hF), "74155 section 2")
          `CHECK(y157 == (g ? 4'd0 : (s ? b : a)), "74157")
          `CHECK(eq8242 === (i == j), "8242 wired-AND equality")
        end
    `DONE("tb_msi_comb")
  end
endmodule
