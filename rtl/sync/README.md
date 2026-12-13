# Synchronous twins

Same ports and behaviour as the asynchronous models in `rtl/ttl`, plus one extra input,
`CLK` (the common system clock). Each part samples its own clock pins on `CLK`, finds the
edge it cares about, and updates its state on that `CLK` edge. Asynchronous clear, preset
and load still act at once on the outputs (they are combinational overrides) and are
written into the state on the next `CLK` edge. These versions synthesise on an FPGA.

Requirement: `CLK` must be fast enough that every pulse on a chip's clock pin lasts at
least one `CLK` period high and one low. For the VT52, run `CLK` at 2x or more the
13.824 MHz dot clock (27.648 MHz or faster), or derive the dot clock as a clock enable.

Combinational parts (gates, decoders, muxes, comparators, ROMs) need no twin: use the
`rtl/ttl` / `rtl/mem` files directly (synthesis ignores the `#` delays).
