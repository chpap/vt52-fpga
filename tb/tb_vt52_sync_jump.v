// tb_vt52_sync_jump -- tb_vt52_sync with FLAG L held low, so every test jumps.
`define FLAG_INIT 1'b0
`define TB_NAME "tb_vt52_sync_jump"
`include "tb_vt52_sync.v"
