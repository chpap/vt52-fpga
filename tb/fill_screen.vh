// FILL_SCREEN_TASK(name, top) declares a task that writes printable codes
// (041..176) straight into both 2102 pages of a vt52 or vt52_sync instance,
// leaving out the firmware's scratchpad: MAME address bits A9 A8 = 1 1 and
// A5 A4 = 1 1, which on the 2102 pins (DP1: ra = X0 X1 X2 X3 A5 A4 Y0 Y1 A1 A0)
// is ra[1:0] = ra[5:4] = 11.
`define FILL_SCREEN_TASK(name, top) \
  task name; \
    integer i; reg [6:0] c; \
    begin \
      for (i = 0; i < 1024; i = i + 1) if (!(i[1:0] == 2'b11 && i[5:4] == 2'b11)) begin \
        c = 7'o41 + (i % 94); \
        top.DP1.E52.mem[i] = c[0]; top.DP1.E51.mem[i] = c[1]; top.DP1.E50.mem[i] = c[2]; \
        top.DP1.E49.mem[i] = c[3]; top.DP1.E48.mem[i] = c[4]; top.DP1.E47.mem[i] = c[5]; \
        top.DP1.E46.mem[i] = c[6]; \
        c = 7'o41 + ((i + 47) % 94); \
        top.DP1.page2.E45.mem[i] = c[0]; top.DP1.page2.E44.mem[i] = c[1]; top.DP1.page2.E43.mem[i] = c[2]; \
        top.DP1.page2.E42.mem[i] = c[3]; top.DP1.page2.E41.mem[i] = c[4]; top.DP1.page2.E40.mem[i] = c[5]; \
        top.DP1.page2.E39.mem[i] = c[6]; \
      end \
    end \
  endtask
