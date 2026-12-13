`timescale 1ns/1ps
// TR1402A UART (Western Digital; same pinout as TR1602A / AY-5-1013 / 6402),
// asynchronous model: it has no system clock and runs on its own pins, like
// the chip. Port names are the TR1402A/TR1602A data sheet names, the same as
// tr1402_stub.v, so it drops into its place.
//
// Ported from Christos Papachristou's TR1602.vhd (vt100-fpga, src/TR1602.vhd,
// Apache-2.0), with the same structure:
//   - control register: transparent latch while CRL is high, cleared by MR
//   - THR: takes TR and is marked full on the rising edge of THRL; moves to the transmit register on a falling TRC edge when that is
//     empty (toggle-flag pairs hand "full" and "empty" between the clock domains)
//   - transmitter: frame built on a rising TRC edge (start, 5-8 data bits LSB
//     first, optional parity, 1 or 2 stop bits), one bit per 16 TRC
//   - receiver: start bit seen on a rising RRC edge, confirmed and every bit
//     sampled 8 RRC later (mid-bit); PE, FE, OE and DR set at the stop bit
// Differences from TR1602.vhd:
//   - THR takes TR at the rising edge of THRL, not the falling one: on the chip
//     the THR follows TR while THRL is low (the VT52 sets DO up during M2U).
//   - DRR (low) clears only DR, as on the chip; in the VHDL a low DRR also
//     holds the whole receiver still while it is low.
//   - SFD floats DR and leaves TRE driven, as the data sheet (and tr1402_stub)
//     says; TR1602.vhd does the opposite. The VT52 ties SFD low.
//   - The 5-bit word with SBS high sends 2 stop bits (the chip sends 1.5);
//     the VHDL does the same. The VT52 uses 7 or 8 bits.
//
// Pin  Name   Function
//  4   RRD    receiver register disconnect (RR8..RR1 float when high)
//  5-12 RR8..RR1 receiver holding register
// 13   PE     parity error
// 14   FE     framing error
// 15   OE     overrun error
// 16   SFD    status flags disconnect (PE, FE, OE, DR, THRE float when high)
// 17   RRC    receiver register clock (16x)
// 18   DRR    data received reset (active low)
// 19   DR     data received
// 20   RI     receiver input
// 21   MR     master reset (high)
// 22   THRE   transmitter holding register empty
// 23   THRL   transmitter holding register load (low)
// 24   TRE    transmitter register empty
// 25   TRO    transmitter register output
// 26-33 TR1..TR8 transmitter holding register
// 34   CRL    control register load
// 35   PI     parity inhibit
// 36   SBS    stop bit select (1 = two)
// 37   WLS2   word length select 2  } WLS2 WLS1: 00 = 5, 01 = 6, 10 = 7, 11 = 8 bits
// 38   WLS1   word length select 1  }
// 39   EPE    even parity enable
// 40   TRC    transmitter register clock (16x)
module tr1402 #(parameter TPD = 50) (
  input  wire       MR,
  input  wire       CRL, PI, SBS, WLS1, WLS2, EPE,
  input  wire       TRC,
  input  wire [8:1] TR,
  input  wire       THRL,
  output wire       TRO, THRE, TRE,
  input  wire       RRC,
  input  wire       RI,
  input  wire       DRR,
  input  wire       RRD,
  input  wire       SFD,
  output wire [8:1] RR,
  output wire       DR, PE, FE, OE
);
  // ---- control register (transparent latch)
  reg       r_pi = 1'b0, r_sbs = 1'b0, r_epe = 1'b0;
  reg [1:0] r_wls = 2'b00;
  always @*
    if (MR) begin r_pi = 1'b0; r_sbs = 1'b0; r_wls = 2'b00; r_epe = 1'b0; end
    else if (CRL) begin r_pi = PI; r_sbs = SBS; r_wls = {WLS2, WLS1}; r_epe = EPE; end

  wire [3:0] wlen = 4'd5 + r_wls;

  function parity(input [7:0] d, input [3:0] len, input even);
    integer i; reg p;
    begin
      p = 1'b0;
      for (i = 0; i < 8; i = i + 1) if (i < len) p = p ^ d[i];
      parity = even ? p : ~p;
    end
  endfunction

  // ---- transmitter holding register
  reg [7:0] th_reg = 8'h00, tx_reg = 8'h00;
  reg       thr_flag = 1'b0, thr_flag_held = 1'b1;   // THR empty = flag ^ held
  reg       tr_flag = 1'b0, tr_flag_held = 1'b1;     // TR empty  = flag ^ held
  wire      thr_empty = thr_flag ^ thr_flag_held;
  wire      tr_empty  = tr_flag ^ tr_flag_held;

  always @(posedge THRL or posedge MR)
    if (MR) begin
      th_reg <= 8'h00; thr_flag_held <= ~thr_flag;
    end else begin
      th_reg <= TR;                                  // value at the end of the pulse
      thr_flag_held <= thr_flag;                     // THR now full
    end

  // THR -> transmit register on a falling TRC edge
  always @(negedge TRC or posedge MR)
    if (MR) begin
      tx_reg <= 8'h00; tr_flag_held <= ~tr_flag;
    end else if (tr_empty && !thr_empty) begin
      tx_reg <= th_reg;
      thr_flag <= ~thr_flag;                         // THR empty again
      tr_flag_held <= tr_flag;                       // TR full
    end

  // ---- transmitter: frame and shift, one bit per 16 TRC
  reg [12:0] tx_shift = 13'h1FFF;
  reg  [3:0] tx_bit_cnt = 0, tx_div = 0;
  reg        tx_busy = 1'b0, r_tre = 1'b1, r_tro = 1'b1;
  reg [12:0] frame;
  integer    j;
  always @(posedge TRC or posedge MR)
    if (MR) begin
      tx_div <= 0; tx_shift <= 13'h1FFF; tx_bit_cnt <= 0;
      tx_busy <= 1'b0; r_tre <= 1'b1; r_tro <= 1'b1;
    end else if (!tx_busy) begin
      r_tre <= tr_empty;
      if (!tr_empty) begin
        tx_div <= 0; tx_busy <= 1'b1; r_tre <= 1'b0;
        frame = 13'h1FFF;
        frame[0] = 1'b0;                             // start bit
        for (j = 0; j < 8; j = j + 1) if (j < wlen) frame[1 + j] = tx_reg[j];
        if (!r_pi) begin
          frame[1 + wlen] = parity(tx_reg, wlen, r_epe);
          tx_bit_cnt <= r_sbs ? 4 + wlen : 3 + wlen;
        end else
          tx_bit_cnt <= r_sbs ? 3 + wlen : 2 + wlen;
        tx_shift <= frame;
        tr_flag <= ~tr_flag;                         // TR empty again
      end else
        r_tro <= 1'b1;                               // idle (mark)
    end else begin
      tx_div <= tx_div + 1;
      if (tx_div == 15) begin
        r_tro <= tx_shift[0];
        tx_shift <= {1'b1, tx_shift[12:1]};
        if (tx_bit_cnt > 1) tx_bit_cnt <= tx_bit_cnt - 1;
        else begin tx_busy <= 1'b0; r_tre <= 1'b1; end
      end
    end

  // ---- receiver: 16x oversampling, sample at count 7 (mid-bit)
  reg  [3:0] rx_div = 0, rx_bit_cnt = 0;
  reg        rx_busy = 1'b0;
  reg  [7:0] rx_shift = 8'h00, rhr = 8'h00;
  reg        r_pe = 1'b0, r_fe = 1'b0, r_oe = 1'b0;
  reg        dr_set = 1'b0, dr_clr = 1'b0;           // toggle pair: DR = set ^ clr
  wire       r_dr = dr_set ^ dr_clr;
  integer    i;
  always @(posedge RRC or posedge MR)
    if (MR) begin
      rx_div <= 0; rx_busy <= 1'b0; rx_bit_cnt <= 0; rx_shift <= 8'h00;
      r_pe <= 1'b0; r_fe <= 1'b0; r_oe <= 1'b0; rhr <= 8'h00;
    end else if (!rx_busy) begin
      if (!RI) begin rx_busy <= 1'b1; rx_div <= 0; rx_bit_cnt <= 0; end
    end else begin
      rx_div <= rx_div + 1;
      if (rx_div == 7) begin
        if (rx_bit_cnt == 0) begin
          if (!RI) rx_bit_cnt <= 1;
          else     rx_busy <= 1'b0;                  // false start bit
        end else if (rx_bit_cnt <= wlen) begin
          rx_shift[rx_bit_cnt - 1] <= RI;
          rx_bit_cnt <= rx_bit_cnt + 1;
        end else if (!r_pi && rx_bit_cnt == wlen + 1) begin
          r_pe <= RI != parity(rx_shift, wlen, r_epe);
          rx_bit_cnt <= rx_bit_cnt + 1;
        end else begin                               // stop bit
          r_fe <= !RI;
          r_oe <= r_dr;
          for (i = 0; i < 8; i = i + 1) rhr[i] <= (i < wlen) ? rx_shift[i] : 1'b0;
          if (!r_dr) dr_set <= ~dr_set;              // DR high
          rx_busy <= 1'b0;
        end
      end
    end

  // MR, or DRR low, clears DR (level, asynchronous; a character that ends
  // while DRR is held low leaves DR low)
  always @* if (MR || !DRR) dr_clr = dr_set;

  // ---- outputs
  assign #TPD TRO  = r_tro;
  assign #TPD RR   = RRD ? 8'bz : rhr;
  assign #TPD PE   = SFD ? 1'bz : (r_pe & ~r_pi);
  assign #TPD FE   = SFD ? 1'bz : r_fe;
  assign #TPD OE   = SFD ? 1'bz : r_oe;
  assign #TPD THRE = SFD ? 1'bz : thr_empty;
  assign #TPD TRE  = r_tre;
  assign #TPD DR   = SFD ? 1'bz : r_dr;
endmodule
