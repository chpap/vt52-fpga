# Run all testbenches with Icarus Verilog:  make        (or: make tb_uart)
IVERILOG ?= iverilog
VVP      ?= vvp
RTL  := $(wildcard rtl/ttl/*.v rtl/ttl/extra/*.v rtl/mem/*.v rtl/uart/*.v rtl/misc/*.v rtl/sync/*.v)
TBS  := tb_gates tb_msi_comb tb_counters tb_memory tb_uart tb_sync_equiv

all: $(TBS)

roms/23-124a9.hex:
	./tools/fetch_roms.sh

build/ucode_ref.hex: roms/23-124a9.hex
	mkdir -p build
	python3 -I tools/ucode_ref.py roms build/ucode_ref.hex

tb_memory: build/ucode_ref.hex

$(TBS): %: tb/%.v $(RTL)
	@mkdir -p build
	$(IVERILOG) -g2005 -Wall -Wno-timescale -I tb -o build/$@.vvp tb/$@.v $(RTL)
	cd tb && $(VVP) -n ../build/$@.vvp

clean:
	rm -rf build

.PHONY: all clean $(TBS)
