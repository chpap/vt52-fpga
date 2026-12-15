// tb_chargen -- the character generator board (chargen.v, page 42).
//   1. On its own: every one of the 1024 addresses {DO, AC2..0}, CD = the
//      inverse of the ROM's dot bits, after the 2608 access time.
//   2. In the whole async machine: once the firmware has cleared the screen,
//      the screen RAM is filled with printable characters (written straight
//      into the 2102 models), and every character the video shift register
//      loads is followed on VID Z H dot by dot: a blank column, then the ROM
//      row for {DO, AC2..0} at the load, CD6 first.
`timescale 1ns/1ps
`ifndef MS
`define MS 100
`endif
module tb_chargen;
  `include "check.vh"

  reg  [7:0] rom [0:1023];
  initial $readmemh("../roms/23-002b4.hex", rom);

  // ---------------------------------------------------------------- 1. the board alone
  reg  [2:0] ac = 0;
  reg  [6:0] dob = 0;
  wire [6:0] cd;
  chargen U (.AC(ac), .DO(dob), .CD(cd));

  // ---------------------------------------------------------------- 2. in the machine
  wire OSC;
  osc #(.FREQ_MHZ(13.824)) E1 (.OUT(OSC));
  wire [6:0] AC, DO, CD;
  wire B_OSC_A, VSR_LD_H, VID, CURSOR_LD_H, INIT_L, SYNC_L, VERT_H;
  tri1 CTRL_KEY_L;
  vt52 dut (
    .OSC(OSC), .DIS_OSC_L(1'b1), .EXT_H(1'b1), .R_INIT_H(1'b0),
    .CSF_L(1'b1), .CCF_L(1'b1), .COP_L(1'bz), .KEY_UP_H(1'b1),
    .B_OSC_A(B_OSC_A), .VSR_LD_H(VSR_LD_H), .VID_Z_H(VID), .CURSOR_LD_H(CURSOR_LD_H),
    .INIT_L(INIT_L), .SYNC_L(SYNC_L), .VERT_H(VERT_H), .AC(AC), .DO(DO), .CD(CD),
    .REC_DATA_H(1'b0), .OFF_LINE_L(1'b1), .CTRL_KEY_L(CTRL_KEY_L), .BRK_KEY_L(1'b1)
  );

  // Fill both RAM pages with printable codes, except the scratchpad.
  `include "fill_screen.vh"
  `FILL_SCREEN_TASK(fill, dut)

  // Follow each load: the register loads on the B OSC A edge while VSR LD H is
  // high; VID Z H then shows the blank column, D6 .. D0 on the following edges.
  reg        filled = 0, cursor;
  reg  [7:0] exp;
  reg  [6:0] code;
  integer    k = -1, nchar = 0, nbad = 0, nlit = 0, ncur = 0;
  always @(posedge B_OSC_A) begin
    if (k >= 0 && k < 8) begin
      #30;
      if (VID !== exp[7 - k]) begin
        nbad = nbad + 1;
        if (nbad <= 5) $display("    char %o row %0d dot %0d: VID %b, expected %b", code, exp, k, VID, exp[7 - k]);
      end
      if (VID === 1'b1) nlit = nlit + 1;
      k = k + 1;
    end
    if (filled && VSR_LD_H === 1'b1 && INIT_L === 1'b1) begin
      code = DO;
      exp  = {1'b0, rom[{DO, AC[2:0]}][6:0]};
      k    = 0;
      nchar = nchar + 1;
    end
  end

  // ---- one frame of VID Z H as a picture: build/screen.pbm (900 x 256 dots,
  // one row per scan line, starting after a vertical sync)
  integer fd = 0, col = 0, row = -1, i2;
  reg     grab = 0;
  reg [899:0] line;
  always @(posedge B_OSC_A) if (grab && row >= 0 && col < 900) begin line[899 - col] = (VID === 1'b1); col = col + 1; end
  always @(negedge SYNC_L) if (grab) begin
    if (row >= 0) begin
      for (i2 = 899; i2 >= 0; i2 = i2 - 1) $fwrite(fd, "%0d", line[i2]);
      $fwrite(fd, "\n");
    end
    row = row + 1; col = 0; line = 0;
    if (row == 256) begin grab = 0; $fclose(fd); end
  end

  integer i, nb = 0;
  initial begin
    // part 1
    for (i = 0; i < 1024; i = i + 1) begin
      {dob, ac} = i; #500;
      if (cd !== ~rom[i][6:0]) begin
        nb = nb + 1;
        if (nb <= 5) $display("    address %o: CD %b, ROM %b", i, cd, rom[i][6:0]);
      end
    end
    $display("  board alone: 1024 addresses, %0d mismatches", nb);
    `CHECK(nb == 0, "CD = inverted ROM dots")
    // part 2
    #(40_000_000 - 512_000);
    fill; filled = 1;
    @(negedge VERT_H); @(negedge VERT_H);
    fd = $fopen("../build/screen.pbm", "w");
    $fwrite(fd, "P1\n900 256\n");
    grab = 1;
    #(`MS * 1_000_000 - $realtime);
    $display("  machine: %0d characters followed on VID Z H, %0d lit dots, %0d mismatches", nchar, nlit, nbad);
    `CHECK(nchar > 5000 && nlit > 10000 && nbad == 0, "video = character ROM rows")
    `DONE("tb_chargen")
  end
endmodule
