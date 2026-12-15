// tb_vt52 -- the whole machine (RUT1-3, DP1-3) running the real microcode,
// checked instruction by instruction against a reference model of the VT52
// processor written from MAME's vt50.cpp (execute_te/tf/tw/tg/th/tj).
//
// The model is stepped by the DUT's own time-state pulses: each pulse's
// effect is applied when the pulse ends (the counters on DP3 count on the
// trailing edge). Video auto-increments of X follow AUTO INC X H.
// ram_do (MAME's memory buffer) is the DUT's DO; the model keeps its own copy
// of the screen RAM, and every DO load is checked against it.
//
// Checked:
//   - at every TE: PC, AC, X, X8, Y, B, mode against the model
//   - every RAM write: LD RAM L when the model's write FF is set, the data on
//     DI and the address
//   - every memory buffer load (T2H) without a write pending: DO = model RAM
//   - jump conditions that come from outside DP2/DP3 are read from the DUT's
//     own inputs (UART flags, timing, keyboard); the others are computed
`timescale 1ns/1ps
`ifndef MS
`define MS 60
`endif
module tb_vt52;
  `include "check.vh"

  reg  R_INIT_H = 1'b0;
  reg  CSF_L = 1'b0, CCF_L = 1'b0, KEY_UP_H = 1'b1;
  time t_w = 0;                    // last RAM write (DO staleness check)
  reg  [6:0] w_old;
  wire [6:0] AC, DI, DO, X;
  wire [4:0] B, Y;
  wire [9:0] PC;
  wire B_OSC_A, TE, TF, TW, TG, TH, TJ, T2H, EN_CYCLE_L, HORIZ_L, SYNC_L, H_FLY_H;
  wire VERT_H, TSC_L, AUTO_INC_X_H, VSR_LD_H, CURSOR_LD_H, HZ60_J, INIT_L, VID_Z_H;
  wire UR, UT, EOC, KEY_CLICK_L, A, D, E, F, G, H, BB, BC, TRANS_DATA_L;
  wire LD_PC_L, PC_CLK_L, X8, MODE1_L, FLAG_L, LD_RAM_L, CURSOR_H, B_CURSOR_H;
  wire C_LD_L, CEN_L, GRAPHIC_L;
  tri1 BELL_L;
  tri1 CTRL_KEY_L;

  wire OSC;
  osc #(.FREQ_MHZ(13.824)) E1 (.OUT(OSC));

  vt52 #(.KB(0)) dut (
    .OSC(OSC), .DIS_OSC_L(1'b1), .EXT_H(1'b1), .R_INIT_H(R_INIT_H),
    .B_OSC_A(B_OSC_A), .TE(TE), .TF(TF), .TW(TW), .TG(TG), .TH(TH), .TJ(TJ), .T2H(T2H),
    .EN_CYCLE_L(EN_CYCLE_L), .HORIZ_L(HORIZ_L), .SYNC_L(SYNC_L), .H_FLY_H(H_FLY_H),
    .VERT_H(VERT_H), .TSC_L(TSC_L), .AUTO_INC_X_H(AUTO_INC_X_H), .VSR_LD_H(VSR_LD_H),
    .CURSOR_LD_H(CURSOR_LD_H), .HZ60_J(HZ60_J), .INIT_L(INIT_L), .VID_Z_H(VID_Z_H),
    .CSF_L(CSF_L), .CCF_L(CCF_L), .COP_L(1'bz), .KEY_UP_H(KEY_UP_H),
    .C_LD_L(C_LD_L), .CEN_L(CEN_L), .GRAPHIC_L(GRAPHIC_L), .BELL_L(BELL_L),
    .AC(AC), .DI(DI), .DO(DO), .B(B), .X(X), .Y(Y), .X8(X8),
    .MODE1_L(MODE1_L), .FLAG_L(FLAG_L), .DP2_LD_RAM_L(LD_RAM_L),
    .DP3_CURSOR_H(CURSOR_H), .DP1_B_CURSOR_H(B_CURSOR_H),
    .UR(UR), .UT(UT), .EOC(EOC), .KEY_CLICK_L(KEY_CLICK_L),
    .A(A), .D(D), .E(E), .F(F), .G(G), .H(H), .BB(BB), .BC(BC),
    .REC_DATA_H(1'b0), .OFF_LINE_L(1'b1), .TRANS_DATA_L(TRANS_DATA_L),
    .CTRL_KEY_L(CTRL_KEY_L), .BRK_KEY_L(1'b1),
    .PC(PC), .LD_PC_L(LD_PC_L), .PC_CLK_L(PC_CLK_L)
  );

  // ---- ROM image (as tb_rut3)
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

  // ---- reference model state (MAME names)
  reg  [6:0] m_ac, m_x;
  reg  [4:0] m_y, m_b;
  reg        m_x8, m_mode, m_done, m_write, m_test, m_load;
  reg  [9:0] m_pc;
  reg  [1:0] m_page;                // RUT3 E42 page counter
  reg  [7:0] inst;
  reg  [6:0] wdata;
  reg        m_wrote = 0;           // MAME's ram_do = written data, from TG to the next TE
  wire [6:0] rdo = m_wrote ? wdata : DO;
  reg  [10:0] waddr;
  reg  [6:0] mram [0:2047];
  reg        started = 0, synced = 0;
  integer    ninst = 0, njump = 0, nwrite = 0, nload = 0, nmode = 0, ninc = 0;
  integer    nzcav = 0, nbell = 0, nm2a = 0, nm2x = 0, nb2y = 0;
  integer    cond_seen [0:15];
  initial for (i = 0; i < 2048; i = i + 1) mram[i] = 7'd0;
  initial for (i = 0; i < 16; i = i + 1) cond_seen[i] = 0;

  // translate_xy for the VT52 (ybits = 5)
  function [10:0] xy (input [6:0] x, input x8, input [4:0] y);
    reg [6:0] xx; reg [9:0] ys;
    begin
      xx = x ^ (x8 ? 7'd8 : 7'd0);
      ys = {y[4:1], 6'd0};
      if (xx[6] || ys[9:8] == 2'b11)
        xy = {y[0], 2'b11, y[2:1], y[4:3], xx[3:0]};
      else
        xy = {y[0], ys[9:6], xx[5:0]};
    end
  endfunction

  // ---- start: copy the DUT state once the processor runs and the mode is known
  always @(posedge TE) if (INIT_L === 1'b1) begin
    if (!started) begin
      if (MODE1_L !== 1'bx && ^AC !== 1'bx && ^X !== 1'bx && ^Y !== 1'bx && X8 !== 1'bx) begin
        started = 1;
        m_pc = PC; m_page = PC[9:8]; m_ac = AC; m_x = X; m_x8 = X8; m_y = Y; m_b = B;
        m_mode = !MODE1_L; m_done = 1'b0; m_write = 1'b0; m_test = 1'b0;
        $display("  model synced at %0t, PC %o", $time, PC);
      end
    end else begin
      `CHECK(PC === m_pc, "PC")
      `CHECK(AC === m_ac, "AC")
      `CHECK(X === m_x && X8 === m_x8, "X, X8")
      `CHECK(Y === m_y, "Y")
      `CHECK(MODE1_L === !m_mode, "mode")
      if (PC !== m_pc || AC !== m_ac || X !== m_x || X8 !== m_x8 || Y !== m_y || MODE1_L !== !m_mode)
        $display("    after %0d: PC %o/%o AC %o/%o X %o/%o X8 %b/%b Y %o/%o M %b/%b (inst %o)",
                 ninst, PC, m_pc, AC, m_ac, X, m_x, X8, m_x8, Y, m_y, !MODE1_L, m_mode, inst);
      if (errors > 20) `DONE("tb_vt52")
      ninst = ninst + 1;
    end
    if (started) inst = rom[m_pc];
  end

  // ---- TE
  always @(negedge TE) if (started) begin
    if (inst[3] && !inst[7]) case (inst[6:4])
      3'd0: begin m_x = 0; m_y = 0; m_x8 = 0; end      // ZXZY
      3'd1: m_x8 = !m_x8;                              // X8
      3'd2: begin m_x = m_x + 1; m_y = m_y - 1; end    // IXDY
      3'd3: m_x = m_x + 1;                             // IX
      3'd4: m_ac = 0;                                  // ZA
      3'd5: begin m_mode = 1; nmode = nmode + 1; end   // M1
      3'd6: begin m_x = 0; m_x8 = 0; end               // ZX
      3'd7: begin m_mode = 0; nmode = nmode + 1; end   // M0
    endcase
    m_test = 0; m_load = 0; m_wrote = 0;
    if (!inst[7]) m_done = 0;
    else if (!m_mode) m_ac = m_ac + 1;
  end

  // ---- TF
  always @(negedge TF) if (started) begin
    if (inst[2] && !inst[7]) case (inst[6:4])
      3'd0: begin m_x = m_x - 1; m_y = m_y - 1; end    // DXDY
      3'd1, 3'd2: m_ac = m_ac + 1;                     // IA, IA1
      3'd3: m_y = m_y + 1;                             // IY
      3'd4: m_y = m_y - 1;                             // DY
      3'd5: m_page = m_page + 1;                       // IROM: page for the next jump
      3'd6: m_x = m_x - 1;                             // DX
      3'd7: m_ac = m_ac - 1;                           // DA
    endcase
  end

  // ---- video: AUTO INC X H (IXH ends when it falls)
  always @(negedge AUTO_INC_X_H) if (started) begin m_x = m_x + 1; ninc = ninc + 1; end

  // ---- TW (DO is the memory buffer loaded during TE/TF)
  always @(negedge TW) if (started) begin
    if ((inst & 8'o217) == 0) case (inst[6:4])
      3'd2: begin m_y = m_b; nb2y = nb2y + 1; end      // B2Y
      3'd3: nbell = nbell + 1;                         // CBFF
      3'd4: begin m_ac = m_ac - 7'o20; nzcav = nzcav + 1; end   // ZCAV (VT52)
      3'd7: m_y = 0;                                   // HPR!ZY
      default: ;
    endcase
    if (inst[0] && !inst[7]) m_test = 1;
    if (inst[7]) m_write = (m_mode || m_ac >= rdo) && !m_done;
    else m_write = (inst & 8'o162) == 8'o022 || (inst & 8'o162) == 8'o062 || (inst & 8'o162) == 8'o122;
    if (m_write) m_done = 1;
  end

  // DUT RAM address in MAME's bit order (DP1: ra = X0 X1 X2 X3 A5 A4 Y0 Y1 A1 A0)
  wire [9:0] ra = dut.DP1.ra;
  wire [10:0] dut_addr = {dut.dp3_page1_sel_l, ra[0], ra[1], ra[2], ra[3], ra[4], ra[5], ra[6], ra[7], ra[8], ra[9]};

  // ---- TG: the write (LD RAM L from TW to TG)
  always @(posedge TG) if (started) begin
    `CHECK(LD_RAM_L === !m_write, "LD RAM L = write FF")
    if (m_write) begin
      case (inst & 8'o362)
        8'o022: wdata = m_ac;                          // A2M
        8'o062: wdata = {2'b00, m_b};                  // B2M
        8'o122: wdata = DI;                            // U2M (UART is a stub)
        default: wdata = inst[6:0];                    // LD
      endcase
      waddr = xy(m_x, m_x8, m_y);
      if (!(inst[7] && !m_mode)) `CHECK(DI === wdata, "RAM write data (DI)")
      `CHECK({dut.dp3_page2_sel_l, dut.dp3_y, dut.DP1.DP1_A5, dut.DP1.DP1_A4} !== 7'bx, "RAM address known")
      w_old = mram[waddr]; t_w = $time;
      mram[waddr] = DI; m_wrote = 1; wdata = DI;
      `CHECK(dut_addr === waddr, "RAM write address")
      if (dut_addr !== waddr) $display("    write address %o, model %o (inst %o)", dut_addr, waddr, inst);
      nwrite = nwrite + 1;
      m_write = 0;
    end
  end

  // ---- every memory buffer load, when no write is pending: DO = model RAM.
  // The 2102s take TACC (500 ns) to follow a new address, so a load less than
  // 600 ns after X or Y changed may still hold the cell at the old address.
  // hist_a[0] is the current address; hist_t[k] is when hist_a[k] stopped being current.
  reg  [10:0] cur_a = 0;
  reg  [10:0] hist_a [0:3];
  time        hist_t [0:3];
  integer k;
  initial for (k = 0; k < 4; k = k + 1) begin hist_a[k] = 0; hist_t[k] = 0; end
  always @(m_x or m_x8 or m_y) if (started && xy(m_x, m_x8, m_y) != cur_a) begin
    for (k = 3; k > 1; k = k - 1) begin hist_a[k] = hist_a[k-1]; hist_t[k] = hist_t[k-1]; end
    hist_a[1] = cur_a; hist_t[1] = $time;
    cur_a = xy(m_x, m_x8, m_y); hist_a[0] = cur_a;
  end
  integer nstale = 0;
  reg stale;
  always @(negedge T2H) if (started && LD_RAM_L === 1'b1) begin
    #30;
    stale = 0;
    for (k = 1; k < 4; k = k + 1)
      if ($time - hist_t[k] < 600 && DO === mram[hist_a[k]]) stale = 1;
    if ($time - t_w < 600 && cur_a == waddr && DO === w_old) stale = 1;
    if (DO !== mram[cur_a] && stale) nstale = nstale + 1;
    else begin
      `CHECK(DO === mram[cur_a], "DO = model RAM[X, Y]")
      if (DO !== mram[cur_a])
        $display("    DO %o, model %o at %o (X %o Y %o)", DO, mram[cur_a], cur_a, m_x, m_y);
    end
    nload = nload + 1;
  end

  // ---- TH
  always @(negedge TH) if (started) begin
    case (inst & 8'o362)
      8'o002: begin m_ac = rdo; nm2a = nm2a + 1; end    // M2A
      8'o102: begin m_x = rdo; nm2x = nm2x + 1; end     // M2X
      8'o142: m_b = rdo[4:0];                           // M2B
      default: ;
    endcase
    if (m_test) begin
      case ({m_mode, inst[6:4]})
        4'o00: m_load = CSF_L;                         // PSCJ
        4'o01: m_load = (m_ac & 7) != 7;               // TABJ
        4'o02: m_load = KEY_CLICK_L;                   // KCLJ
        4'o03: m_load = HZ60_J;                        // FRQJ
        4'o04: m_load = CCF_L;                         // PRQJ
        4'o05: m_load = 1;                             // COPJ (pull-up)
        4'o06: m_load = !(EOC && UT);                  // UTJ
        4'o07: m_load = TSC_L;                         // TOSJ
        4'o10: m_load = UR;                            // URJ
        4'o11: m_load = m_ac == rdo;                    // AEMJ
        4'o12: m_load = m_ac < rdo;                     // ALMJ
        4'o13: m_load = m_ac != (m_x ^ (m_x8 ? 7'd8 : 7'd0));  // ADXJ
        4'o14: m_load = m_ac == rdo;                    // AEM2J
        4'o15: m_load = 1;                             // TRUJ
        4'o16: m_load = SYNC_L;                        // VSCJ
        4'o17: m_load = KEY_UP_H;                      // KEYJ
      endcase
      cond_seen[{m_mode, inst[6:4]}] = cond_seen[{m_mode, inst[6:4]}] + 1;
    end
    // PC + 1; the ROM page counter also steps at xx377 (as tb_rut3).
    // A jump loads PC = page : target (MAME execute_th / execute_tj).
    if (m_pc[7:0] == 8'hFF) m_page = m_page + 1;
    m_pc = m_pc + 1;
    if (m_test) begin
      if (m_load) begin m_pc = {m_page, rom[m_pc]}; njump = njump + 1; end
      else m_pc = m_pc + 1;
    end
  end

  integer nc;
  initial begin
    #(`MS * 1_000_000);
    $display("  %0d instructions: %0d jumps, %0d RAM writes, %0d DO loads checked (%0d within TACC of an address change or write)",
             ninst, njump, nwrite, nload, nstale);
    $display("  %0d mode changes, %0d video X increments, M2A %0d, M2X %0d, B2Y %0d, ZCAV %0d, bell %0d",
             nmode, ninc, nm2a, nm2x, nb2y, nzcav, nbell);
    nc = 0;
    for (i = 0; i < 16; i = i + 1) if (cond_seen[i] > 0) nc = nc + 1;
    $display("  jump conditions tested: %0d of 16 (M0: %0d %0d %0d %0d %0d %0d %0d %0d, M1: %0d %0d %0d %0d %0d %0d %0d %0d)",
             nc, cond_seen[0], cond_seen[1], cond_seen[2], cond_seen[3], cond_seen[4],
             cond_seen[5], cond_seen[6], cond_seen[7], cond_seen[8], cond_seen[9],
             cond_seen[10], cond_seen[11], cond_seen[12], cond_seen[13], cond_seen[14], cond_seen[15]);
    `CHECK(started, "model synced")
    `CHECK(ninst > 1000, "instructions checked")
    `CHECK(nwrite > 100, "RAM writes checked")
    `DONE("tb_vt52")
  end
endmodule
