`timescale 1ns/1ps
// TR1402A UART, synchronous twin of tr1402.v: same ports plus the common CLK.
// Same logic as tr1402.v (a port of TR1602.vhd from vt100-fpga), but
// everything runs on CLK and the chip's own clock pins are only sampled: TRC (both edges), RRC (rising) and THRL (both
// edges) become one-CLK strobes, and data is taken from the CLK cycle before
// the edge, as in the other twins (rtl/sync/README.md: each pin must stay high
// and low for at least one CLK). MR and DRR act at once on the outputs and are
// written into the state on the next CLK edge. Floating outputs (RRD, SFD
// high) read 1, as on the board's pull-ups.
module tr1402_sync #(parameter TPD = 50) (
  input  wire       CLK,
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
  wire trc_rise, trc_fall, rrc_rise, rrc_fall, thrl_rise, thrl_fall;
  sync_edge e_trc  (.CLK(CLK), .PIN(TRC),  .RISE(trc_rise),  .FALL(trc_fall));
  sync_edge e_rrc  (.CLK(CLK), .PIN(RRC),  .RISE(rrc_rise),  .FALL(rrc_fall));
  sync_edge e_thrl (.CLK(CLK), .PIN(THRL), .RISE(thrl_rise), .FALL(thrl_fall));
  reg [8:1] tr_d = 8'h00;
  reg       ri_d = 1'b1;
  always @(posedge CLK) begin tr_d <= TR; ri_d <= RI; end

  // ---- control register: transparent latch with registered feedback
  reg  [4:0] cr_q = 5'b0;
  wire [4:0] cr = MR ? 5'b0 : CRL ? {PI, SBS, WLS2, WLS1, EPE} : cr_q;
  always @(posedge CLK) cr_q <= cr;
  wire       r_pi = cr[4], r_sbs = cr[3], r_epe = cr[0];
  wire [3:0] wlen = 4'd5 + cr[2:1];

  function parity(input [7:0] d, input [3:0] len, input even);
    integer i; reg p;
    begin
      p = 1'b0;
      for (i = 0; i < 8; i = i + 1) if (i < len) p = p ^ d[i];
      parity = even ? p : ~p;
    end
  endfunction

  // ---- transmitter holding register and transmit register
  reg [7:0] th_reg = 8'h00, tx_reg = 8'h00;
  reg       thr_full = 1'b0, tr_full = 1'b0;
  wire      thr_empty = ~thr_full;
  wire      tr_empty  = ~tr_full;

  // ---- transmitter
  reg [12:0] tx_shift = 13'h1FFF;
  reg  [3:0] tx_bit_cnt = 0, tx_div = 0;
  reg        tx_busy = 1'b0, r_tre = 1'b1, r_tro = 1'b1;
  reg [12:0] frame;
  integer    j;
  always @(posedge CLK)
    if (MR) begin
      th_reg <= 8'h00; tx_reg <= 8'h00; thr_full <= 1'b0; tr_full <= 1'b0;
      tx_div <= 0; tx_shift <= 13'h1FFF; tx_bit_cnt <= 0;
      tx_busy <= 1'b0; r_tre <= 1'b1; r_tro <= 1'b1;
    end else begin
      if (thrl_rise) begin th_reg <= tr_d; thr_full <= 1'b1; end
      if (trc_fall && tr_empty && thr_full) begin
        tx_reg <= th_reg; thr_full <= 1'b0; tr_full <= 1'b1;
      end
      if (trc_rise) begin
        if (!tx_busy) begin
          r_tre <= tr_empty;
          if (tr_full) begin
            tx_div <= 0; tx_busy <= 1'b1; r_tre <= 1'b0;
            frame = 13'h1FFF;
            frame[0] = 1'b0;
            for (j = 0; j < 8; j = j + 1) if (j < wlen) frame[1 + j] = tx_reg[j];
            if (!r_pi) begin
              frame[1 + wlen] = parity(tx_reg, wlen, r_epe);
              tx_bit_cnt <= r_sbs ? 4 + wlen : 3 + wlen;
            end else
              tx_bit_cnt <= r_sbs ? 3 + wlen : 2 + wlen;
            tx_shift <= frame;
            tr_full <= 1'b0;
          end else
            r_tro <= 1'b1;
        end else begin
          tx_div <= tx_div + 1;
          if (tx_div == 15) begin
            r_tro <= tx_shift[0];
            tx_shift <= {1'b1, tx_shift[12:1]};
            if (tx_bit_cnt > 1) tx_bit_cnt <= tx_bit_cnt - 1;
            else begin tx_busy <= 1'b0; r_tre <= 1'b1; end
          end
        end
      end
    end

  // ---- receiver
  reg  [3:0] rx_div = 0, rx_bit_cnt = 0;
  reg        rx_busy = 1'b0;
  reg  [7:0] rx_shift = 8'h00, rhr = 8'h00;
  reg        r_pe = 1'b0, r_fe = 1'b0, r_oe = 1'b0, dr_q = 1'b0;
  wire       r_dr = dr_q & DRR & ~MR;
  integer    i;
  always @(posedge CLK)
    if (MR) begin
      rx_div <= 0; rx_busy <= 1'b0; rx_bit_cnt <= 0; rx_shift <= 8'h00;
      r_pe <= 1'b0; r_fe <= 1'b0; r_oe <= 1'b0; rhr <= 8'h00; dr_q <= 1'b0;
    end else begin
      if (!DRR) dr_q <= 1'b0;
      if (rrc_rise) begin
        if (!rx_busy) begin
          if (!ri_d) begin rx_busy <= 1'b1; rx_div <= 0; rx_bit_cnt <= 0; end
        end else begin
          rx_div <= rx_div + 1;
          if (rx_div == 7) begin
            if (rx_bit_cnt == 0) begin
              if (!ri_d) rx_bit_cnt <= 1;
              else       rx_busy <= 1'b0;
            end else if (rx_bit_cnt <= wlen) begin
              rx_shift[rx_bit_cnt - 1] <= ri_d;
              rx_bit_cnt <= rx_bit_cnt + 1;
            end else if (!r_pi && rx_bit_cnt == wlen + 1) begin
              r_pe <= ri_d != parity(rx_shift, wlen, r_epe);
              rx_bit_cnt <= rx_bit_cnt + 1;
            end else begin
              r_fe <= !ri_d;
              r_oe <= r_dr;
              for (i = 0; i < 8; i = i + 1) rhr[i] <= (i < wlen) ? rx_shift[i] : 1'b0;
              if (DRR) dr_q <= 1'b1;
              rx_busy <= 1'b0;
            end
          end
        end
      end
    end

  // ---- outputs (MR acts at once)
  assign #TPD TRO  = MR | r_tro;
  assign #TPD RR   = RRD ? 8'hFF : (MR ? 8'h00 : rhr);
  assign #TPD PE   = SFD | (r_pe & ~r_pi & ~MR);
  assign #TPD FE   = SFD | (r_fe & ~MR);
  assign #TPD OE   = SFD | (r_oe & ~MR);
  assign #TPD THRE = SFD | MR | thr_empty;
  assign #TPD TRE  = MR | r_tre;
  assign #TPD DR   = SFD | r_dr;
endmodule
