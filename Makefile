# Run all testbenches with Icarus Verilog:  make        (or: make tb_uart, make rut1)
IVERILOG ?= iverilog
VVP      ?= vvp
RTL  := $(wildcard rtl/*.v rtl/ttl/*.v rtl/ttl/extra/*.v rtl/mem/*.v rtl/uart/*.v rtl/misc/*.v rtl/sync/*.v rtl/boards/*.v rtl/video/*.v)
TBS  := tb_gates tb_msi_comb tb_counters tb_memory tb_uart tb_tr1402 tb_sync_equiv tb_rut1 tb_rut2 tb_rut3 tb_dp1 tb_vt52 tb_vt52_sync tb_vt52_sync_alt tb_vga tb_chargen tb_serial tb_kb tb_typing

all: $(TBS)

# ROM images: fetched and converted again when the conversion script changes
roms/.stamp: tools/fetch_roms.sh tools/make_roms.py
	./tools/fetch_roms.sh
	touch $@
roms/23-124a9.hex roms/23-002b4.hex: roms/.stamp

build/ucode_ref.hex: roms/23-124a9.hex
	mkdir -p build
	python3 -I tools/ucode_ref.py roms build/ucode_ref.hex

tb_memory: build/ucode_ref.hex

$(TBS): %: tb/%.v $(RTL) $(wildcard rtl/kb/*.vh tb/*.vh) roms/.stamp
	@mkdir -p build
	$(IVERILOG) -g2005 -Wall -Wno-timescale -I tb -I rtl/kb -o build/$@.vvp tb/$@.v $(RTL)
	cd tb && $(VVP) -n ../build/$@.vvp

# RUT1 sheet: self-checking test, then the GTKWave dump.  make rut1
rut1: tb_rut1 wave

# Waveforms for GTKWave: make wave [WAVE_ARGS="+ms=40 +ports"] [WAVE_FMT=fst]
WAVE_FMT  ?= vcd
WAVE_ARGS ?=
wave: tb/tb_rut1_wave.v $(RTL)
	@mkdir -p build
	$(IVERILOG) -g2005 -Wall -Wno-timescale -I tb -I rtl/kb -o build/tb_rut1_wave.vvp tb/tb_rut1_wave.v $(RTL)
	cd tb && $(VVP) -n ../build/tb_rut1_wave.vvp $(if $(filter fst,$(WAVE_FMT)),-fst) +file=../build/rut1.$(WAVE_FMT) $(WAVE_ARGS)
	@ls -lh build/rut1.$(WAVE_FMT)

# ---------------------------------------------------------------- FPGA boards
# Sources for synthesis: the synchronous top (vt52_sync) and sheets, the sync
# twins of the counters and flip-flops, and the combinational chip models.
# ROM paths in the board tops are relative to this folder.
YOSYS    ?= yosys
TTL_SEQ  := sn74161 sn74164 sn74175 sn74193 sn7474 sn7490 sn7493 sn7495 sn74107 sn74121
SYN_RTL  := rtl/vt52_sync.v $(wildcard rtl/sync/*.v rtl/video/*.v) rtl/mem/prom.v rtl/boards/chargen.v rtl/uart/tr1402_sync.v \
            $(filter-out $(foreach c,$(TTL_SEQ),rtl/ttl/$(c).v rtl/ttl/extra/$(c).v), \
                         $(wildcard rtl/ttl/*.v rtl/ttl/extra/*.v))

# Olimex iCE40HX8K-EVB:  make ice40hx8k_evb   (prog: iceprogduino build/ice40hx8k_evb.bin)
NEXTPNR_ICE40 ?= nextpnr-ice40
ICEPACK       ?= icepack
ICE40_DIR     := boards/ice40hx8k_evb
ice40hx8k_evb: build/ice40hx8k_evb.bin
build/ice40hx8k_evb.json: $(SYN_RTL) $(wildcard rtl/kb/*.vh) $(wildcard $(ICE40_DIR)/*.v) roms/23-124a9.hex roms/23-002b4.hex
	@mkdir -p build
	$(YOSYS) -l build/ice40hx8k_evb_yosys.log -p "read_verilog -defer -I rtl/kb $(SYN_RTL) $(wildcard $(ICE40_DIR)/*.v); synth_ice40 -top ice40hx8k_evb -json $@"
build/ice40hx8k_evb.asc: build/ice40hx8k_evb.json $(ICE40_DIR)/ice40hx8k_evb.pcf
	$(NEXTPNR_ICE40) --hx8k --package ct256 --freq 27.7 --json $< --pcf $(ICE40_DIR)/ice40hx8k_evb.pcf --asc $@
build/ice40hx8k_evb.bin: build/ice40hx8k_evb.asc
	$(ICEPACK) $< $@

# Digilent Nexys A7-100T, routed with nextpnr-himbaechel (Xilinx uarch):  make nexys_a7
# The bitstream step needs prjxray:  PRJXRAY=<prjxray repo> PRJXRAY_DB=<prjxray-db repo>
# (A7-50T board: make nexys_a7 NEXYS_PART=xc7a50tcsg324-1)
NEXTPNR_HIMBAECHEL ?= nextpnr-himbaechel
NEXYS_PART         ?= xc7a100tcsg324-1
NEXYS_DIR          := boards/nexys_a7
nexys_a7: build/nexys_a7.bit
build/nexys_a7.json: $(SYN_RTL) $(wildcard rtl/kb/*.vh) $(wildcard $(NEXYS_DIR)/*.v) roms/23-124a9.hex roms/23-002b4.hex
	@mkdir -p build
	$(YOSYS) -l build/nexys_a7_yosys.log -p "read_verilog -defer -I rtl/kb $(SYN_RTL) $(wildcard $(NEXYS_DIR)/*.v); synth_xilinx -flatten -abc9 -nobram -arch xc7 -top nexys_a7; write_json $@"
build/nexys_a7.fasm: build/nexys_a7.json $(NEXYS_DIR)/nexys_a7.xdc
	$(NEXTPNR_HIMBAECHEL) --device $(NEXYS_PART) --json $< -o xdc=$(NEXYS_DIR)/nexys_a7.xdc -o fasm=$@ --router router2
build/nexys_a7.bit: build/nexys_a7.fasm
	python3 $(PRJXRAY)/utils/fasm2frames.py --part $(NEXYS_PART) --db-root $(PRJXRAY_DB)/artix7 $< build/nexys_a7.frames
	$(PRJXRAY)/build/tools/xc7frames2bit --part_file $(PRJXRAY_DB)/artix7/$(NEXYS_PART)/part.yaml --part_name $(NEXYS_PART) --frm_file build/nexys_a7.frames --output_file $@

clean:
	rm -rf build

.PHONY: all clean wave rut1 ice40hx8k_evb nexys_a7 $(TBS)
