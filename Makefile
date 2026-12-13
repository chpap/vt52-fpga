# Run all testbenches with Icarus Verilog:  make        (or: make tb_uart, make rut1)
IVERILOG ?= iverilog
VVP      ?= vvp
RTL  := $(wildcard rtl/*.v rtl/ttl/*.v rtl/ttl/extra/*.v rtl/mem/*.v rtl/uart/*.v rtl/misc/*.v rtl/sync/*.v rtl/boards/*.v)
TBS  := tb_gates tb_msi_comb tb_counters tb_memory tb_uart tb_sync_equiv tb_rut1 tb_rut2 tb_rut3 tb_vt52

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

# RUT1 sheet: self-checking test, then the GTKWave dump.  make rut1
rut1: tb_rut1 wave

# Waveforms for GTKWave: make wave [WAVE_ARGS="+ms=40 +ports"] [WAVE_FMT=fst]
WAVE_FMT  ?= vcd
WAVE_ARGS ?=
wave: tb/tb_rut1_wave.v $(RTL)
	@mkdir -p build
	$(IVERILOG) -g2005 -Wall -Wno-timescale -I tb -o build/tb_rut1_wave.vvp tb/tb_rut1_wave.v $(RTL)
	cd tb && $(VVP) -n ../build/tb_rut1_wave.vvp $(if $(filter fst,$(WAVE_FMT)),-fst) +file=../build/rut1.$(WAVE_FMT) $(WAVE_ARGS)
	@ls -lh build/rut1.$(WAVE_FMT)

clean:
	rm -rf build

.PHONY: all clean wave rut1 $(TBS)
