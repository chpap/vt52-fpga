// mod_vga -- VT52 on the Olimex MOD-VGA (Rev B, Xilinx Spartan-3A XC3S200A-4VQ100C).
//
// Built from vt52_sync, the synchronous version: the board's 25 MHz oscillator
// (FPGA pin 83, GCLK4) feeds a DCM whose 27.632 MHz CLKFX output is the common
// clock CLK (2 x dot clock); vt52_sync halves it to stand in for the VT52's E1
// 13.824 MHz crystal oscillator (13.816 MHz here, -0.06 %).
//
// The MOD-VGA is an Arduino shield: only the VGA connector, the audio jack,
// the SPI lines and INT reach the FPGA. The board's PS/2 connector goes to the
// Arduino header (D6 = PS2_DATA, D7 = PS2_CLK), not to the FPGA, so the free
// FPGA pins are used and wired by hand (pin numbers from MOD-VGA-32MB Rev B):
//
//   PS2_CLK   FPGA 84 (SPI_CLK)  Arduino D13, UEXT-9    wire D7 -> D13
//   PS2_DATA  FPGA 88 (SPI_CS)   Arduino D9 (SJ1), UEXT-10   wire D6 -> D9
//   UART_RXD  FPGA 86 (SPI_MISO) Arduino D12, UEXT-7    (into the FPGA)
//   UART_TXD  FPGA 85 (SPI_MOSI) Arduino D11, UEXT-8    (out of the FPGA)
//   BTN_L     FPGA 78 (INT)      Arduino D2             push button to GND
//
// The FPGA is not 5 V tolerant: put the keyboard jumper (5V/3V) on 3.3 V, and
// use a 3.3 V USB-serial adapter (UEXT-1 = 3.3 V, UEXT-2 = GND). Run it
// without an Arduino underneath, which would drive the same lines.
//
// Keyboard: read by the keyboard sheet (kb_sync inside vt52_sync).
//
// Serial line: TTL levels (idle high). REC DATA H is low on mark, so the
// receive line is inverted; TRANS DATA L is already high on mark. S1 = 3 (full
// duplex, transmit follows S2) and S2 = G (9600 baud).
//
// On-line / off-line: holding the button on D2 (pulled up in the FPGA, low
// when pressed) for LONG_PRESS_CYC clock cycles (1 s) toggles the terminal
// between on-line and off-line, through vt52_sync's OFF_LINE_L input. It starts
// on-line. The board has no LED.
//
// Every other vt52 input is tied to a fixed value.
//
// Video: the VGA connector (3 bits per colour, 470/1k/1.8k ladders), made by
// vga_doubler from the VT52's 15 kHz signals. The raw 15 kHz monitor signals
// have no free pins on this board.
//
// Other vt52 outputs are left open.
//
// ROM image paths are relative to the directory XST runs in (the repo root).

module mod_vga #(
  parameter LONG_PRESS_CYC = 27_632_000   // 1 s of the 27.632 MHz clock
) (
  input  wire CLK25,       // 83: 25 MHz oscillator
  // VGA connector, 3 bits per colour (bit 2 = 470 ohm, the MSB)
  output wire [2:0] VGA_R, VGA_G, VGA_B,
  output wire VGA_HS, VGA_VS,
  // PS/2 keyboard, wired from the Arduino header (see above)
  inout  wire PS2_CLK, PS2_DATA,
  // 3.3 V serial on UEXT: pin 7 into the FPGA, pin 8 out of it
  input  wire UART_RXD,
  output wire UART_TXD,
  // On-line / off-line: button on Arduino D2 (low when pressed)
  input  wire BTN_L
);

  // ---------------------------------------------------------------- clock
  wire clk, dcm_locked;                 // 27.632 MHz
  vt52_dcm DCM (.clk_in(CLK25), .clk_out(clk), .locked(dcm_locked));

  // ---------------------------------------------------------------- on-line button
  // A press counts as long once BTN_L has stayed low for LONG_PRESS_CYC cycles
  // (bounces restart the count); each long press toggles on_line once.
  reg  [1:0]  btn_s   = 2'b00;          // button pressed, into the clock domain
  reg  [24:0] btn_cnt = 25'd0;
  reg         btn_long = 1'b0;          // this press already counted
  reg         on_line  = 1'b1;
  always @(posedge clk) begin
    btn_s <= {btn_s[0], ~BTN_L};
    if (!btn_s[1]) begin
      btn_cnt  <= 25'd0;
      btn_long <= 1'b0;
    end else if (!btn_long) begin
      if (btn_cnt == LONG_PRESS_CYC - 1) begin
        btn_long <= 1'b1;
        on_line  <= ~on_line;
      end else
        btn_cnt <= btn_cnt + 25'd1;
    end
  end

  // ---------------------------------------------------------------- VT52
  wire sync_l, h_fly_h, vert_h, vid_z_h;
  // No copier: CSF L and CCF L idle high.

  vt52_sync #(
    .S1(3),                             // full duplex, transmit rate follows S2
    .S2(7),                             // G = 9600 baud
    .S3(0),                             // 8n1  - 1: 7e1
    .BRAM(1),                           // ROMs and RAM in block RAM, to fit the XC3S200A
    .ROM_E29("roms/23-124a9.hex"),
    .ROM_E26("roms/23-125a9.hex"),
    .ROM_E37("roms/23-126a9.hex"),
    .ROM_E21("roms/23-127a9.hex"),
    .ROM_CG("roms/23-002b4.hex")
  ) VT52 (
    .CLK(clk),
    // J3
    .DIS_OSC_L(1'b1),                   // oscillator enabled
    .EXT_H(1'b1),
    .R_INIT_H(1'b0),                    // no remote init
    // J1 / J6: timing and video
    .B_OSC_A(), .TE(), .TF(), .TW(), .TG(), .TH(), .TJ(), .T2H(),
    .EN_CYCLE_L(), .HORIZ_L(), .SYNC_L(sync_l), .H_FLY_H(h_fly_h), .VERT_H(vert_h), .TSC_L(),
    .AUTO_INC_X_H(), .VSR_LD_H(), .CURSOR_LD_H(), .HZ60_J(), .INIT_L(), .VID_Z_H(vid_z_h),
    // character generator dots (for test)
    .CD(),
    // jump conditions: no copier / printer flags
    .CSF_L(1'b1), .CCF_L(1'b1), .COP_L(1'b1), .KEY_UP_H(1'b1),      // unused with KB = 1
    // printer port, bell
    .C_LD_L(), .CEN_L(), .GRAPHIC_L(), .BELL_L(),
    // internal buses and test points
    .AC(), .DI(), .DO(), .B(), .X(), .Y(), .X8(), .MODE1_L(), .FLAG_L(),
    .DP2_LD_RAM_L(), .DP3_CURSOR_H(), .DP1_B_CURSOR_H(),
    .UR(), .UT(), .EOC(), .KEY_CLICK_L(),
    .A(), .D(), .E(), .F(), .G(), .H(), .BB(), .BC(),
    // J4: serial line on UEXT (REC DATA H low = mark, TTL idle high)
    .REC_DATA_H(~UART_RXD), .TRANS_DATA_L(UART_TXD),
    .OFF_LINE_L(on_line),               // long press on the D2 button toggles
    // J5: keyboard (the keyboard sheet adds its BREAK key)
    .CTRL_KEY_L(1'b1), .BRK_KEY_L(1'b1),
    .PS2_CLK(PS2_CLK), .PS2_DATA(PS2_DATA),
    // test points
    .PC(), .LD_PC_L(), .PC_CLK_L()
  );

  // ---------------------------------------------------------------- video out
  // VGA: line doubler to 30.72 kHz, white text on black
  wire vga_vid;
  vga_doubler DBL (
    .CLK(clk), .VID(vid_z_h), .SYNC_L(sync_l), .VERT_H(vert_h), .H_FLY_H(h_fly_h),
    .VGA_VID(vga_vid), .VGA_HS(VGA_HS), .VGA_VS(VGA_VS)
  );
  assign VGA_R = {3{vga_vid}};
  assign VGA_G = {3{vga_vid}};
  assign VGA_B = {3{vga_vid}};
endmodule
