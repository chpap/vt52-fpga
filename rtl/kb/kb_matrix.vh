// Keyboard 5411170 sheet 2: the switch matrix and its decoding chips, shared
// by kb.v and kb_sync.v (all combinational). Needs `closed` (128 crosspoints,
// from ps2_vt52_decode.vh) and the ports AC, KEY_UP_H.
//   E6  7442   AC0..AC2 -> row lines f0..f7 (low = row selected); D3 grounded
//   E2, E14, E13, E12, E11, E10, E8, E9, E1, E7  7430: one per column
//              (key addresses 000-007, 010-017, ... 110-117); each input is a
//              row line through a key switch, floating high when it is open
//   E5  74150  AC3..AC6 select the column; W = KEY UP H (low = key down).
//              Strobe: AC7 through W1, or grounded with W1 in (VT52).
//              D10..D15 tied low here, as MAME reads them (key up); the
//              drawing shows no connection.
// Position 000 is closed through jumper W4 (in on the VT52): the firmware's
// end-of-scan marker.
wire [9:0] row_n;
sn7442 E6 (.A(AC[0]), .B(AC[1]), .C(AC[2]), .D(1'b0), .Y_N(row_n));

wire [79:0] sw;                               // sw[c*8 + r]: switch at column c, row r
assign sw = {closed[79:1], (W4 != 0) | closed[0]};
wire [79:0] cin;                              // 7430 inputs
genvar gk;
generate for (gk = 0; gk < 80; gk = gk + 1) begin : xp
  assign cin[gk] = sw[gk] ? row_n[gk % 8] : 1'b1;
end endgenerate

wire [9:0] colk;                              // 7430 outputs = key down in column
sn7430 E2  (.A(cin[0]),  .B(cin[1]),  .C(cin[2]),  .D(cin[3]),  .E(cin[4]),  .F(cin[5]),  .G(cin[6]),  .H(cin[7]),  .Y(colk[0]));
sn7430 E14 (.A(cin[8]),  .B(cin[9]),  .C(cin[10]), .D(cin[11]), .E(cin[12]), .F(cin[13]), .G(cin[14]), .H(cin[15]), .Y(colk[1]));
sn7430 E13 (.A(cin[16]), .B(cin[17]), .C(cin[18]), .D(cin[19]), .E(cin[20]), .F(cin[21]), .G(cin[22]), .H(cin[23]), .Y(colk[2]));
sn7430 E12 (.A(cin[24]), .B(cin[25]), .C(cin[26]), .D(cin[27]), .E(cin[28]), .F(cin[29]), .G(cin[30]), .H(cin[31]), .Y(colk[3]));
sn7430 E11 (.A(cin[32]), .B(cin[33]), .C(cin[34]), .D(cin[35]), .E(cin[36]), .F(cin[37]), .G(cin[38]), .H(cin[39]), .Y(colk[4]));
sn7430 E10 (.A(cin[40]), .B(cin[41]), .C(cin[42]), .D(cin[43]), .E(cin[44]), .F(cin[45]), .G(cin[46]), .H(cin[47]), .Y(colk[5]));
sn7430 E8  (.A(cin[48]), .B(cin[49]), .C(cin[50]), .D(cin[51]), .E(cin[52]), .F(cin[53]), .G(cin[54]), .H(cin[55]), .Y(colk[6]));
sn7430 E9  (.A(cin[56]), .B(cin[57]), .C(cin[58]), .D(cin[59]), .E(cin[60]), .F(cin[61]), .G(cin[62]), .H(cin[63]), .Y(colk[7]));
sn7430 E1  (.A(cin[64]), .B(cin[65]), .C(cin[66]), .D(cin[67]), .E(cin[68]), .F(cin[69]), .G(cin[70]), .H(cin[71]), .Y(colk[8]));
sn7430 E7  (.A(cin[72]), .B(cin[73]), .C(cin[74]), .D(cin[75]), .E(cin[76]), .F(cin[77]), .G(cin[78]), .H(cin[79]), .Y(colk[9]));

sn74150 E5 (.E({6'b0, colk}), .A(AC[3]), .B(AC[4]), .C(AC[5]), .D(AC[6]),
            .G_N((W1 != 0) ? 1'b0 : AC[7]), .W(KEY_UP_H));
