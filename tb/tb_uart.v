`timescale 1ns/1ps
// Two TR1402/AY-5-1013 UARTs back to back (TX of A into RX of B). Each side's clocks are
// independent free-running oscillators, deliberately 1% apart, as on real hardware.
module tb_uart;
`include "check.vh"
  reg xr = 1, cs = 1, np = 1, tsb = 1, nb1 = 1, nb2 = 1, eps = 0;
  reg tclk = 0, rclk = 0;
  always #(1000.0/2/0.1536) tclk = ~tclk;          // 153.6 kHz = 9600 baud x 16
  always #(1000.0/2/0.1536/1.01) rclk = ~rclk;     // receiver 1% fast
  reg [8:1] db = 0; reg ds_n = 1; reg rdav_n = 1;
  wire so, tbmt, eoc, dav, pe, fe, ovr; wire [8:1] rd;
  ay51013 a (.XR(xr), .CS(cs), .NP(np), .TSB(tsb), .NB1(nb1), .NB2(nb2), .EPS(eps),
             .TCP(tclk), .DB(db), .DS_N(ds_n), .SO(so), .TBMT(tbmt), .EOC(eoc),
             .RCP(1'b0), .SI(1'b1), .RDAV_N(1'b1), .RDE_N(1'b1), .SWE_N(1'b0),
             .RD(), .DAV(), .PE(), .FE(), .OR());
  ay51013 b (.XR(xr), .CS(cs), .NP(np), .TSB(tsb), .NB1(nb1), .NB2(nb2), .EPS(eps),
             .TCP(1'b0), .DB(8'h00), .DS_N(1'b1), .SO(), .TBMT(), .EOC(),
             .RCP(rclk), .SI(so), .RDAV_N(rdav_n), .RDE_N(1'b0), .SWE_N(1'b0),
             .RD(rd), .DAV(dav), .PE(pe), .FE(fe), .OR(ovr));
  task send(input [8:1] c); begin
    wait (tbmt === 1'b1); db = c; ds_n = 0; #500; ds_n = 1;
  end endtask
  task expect(input [8:1] c, input [8*24:1] what); begin
    wait (dav === 1'b1); #1000;
    `CHECK(rd === c && pe === 1'b0 && fe === 1'b0, what)
    rdav_n = 0; #500; rdav_n = 1; #500;
    `CHECK(dav === 1'b0, "DAV reset by RDAV")
  end endtask
  integer i;
  initial begin
    #2000 xr = 0; #2000;
    `CHECK(so === 1'b1 && tbmt === 1'b1 && eoc === 1'b1, "idle line marks after reset")
    // 8 data bits, no parity, 2 stop bits (the VT52 default framing)
    for (i = 0; i < 6; i = i + 1) begin
      send(8'h41 + i * 37); expect(8'h41 + i * 37, "8N2 character received");
    end
    // 7 data bits, even parity, 1 stop bit
    cs = 1; nb1 = 0; nb2 = 1; np = 0; eps = 1; tsb = 0; #1000;
    send(8'h53); expect(8'h53, "7E1 character received");
    send(8'h07); expect(8'h07, "7E1 character received");
    // overrun: two characters without clearing DAV
    send(8'h31); send(8'h32);
    wait (dav === 1'b1); #(16*1000.0/0.1536*11);
    `CHECK(ovr === 1'b1 && rd === 8'h32, "overrun flagged, newest char kept")
    `DONE("tb_uart")
  end
  initial begin #50_000_000; $display("FAIL tb_uart: timeout"); $finish; end
endmodule
