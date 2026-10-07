# Makefile for ASCON-AEAD128 Hardware Simulation & Waveforms

IVERILOG = iverilog -g2012
VVP      = vvp
GTKWAVE  = gtkwave

INC_DIRS = -I rtl -I rtl/primitives -I rtl/core

RTL_SRCS = rtl/primitives/*.sv rtl/core/*.sv
TOP_SRCS = $(RTL_SRCS) rtl/ascon_top.sv

WAVE_DIR = sim/waves
SIM_DIR  = sim

all: sim

$(WAVE_DIR):
	mkdir -p $(WAVE_DIR)

# Compile & run Ascon-AEAD core testbench
sim_aead: $(WAVE_DIR)
	$(IVERILOG) $(INC_DIRS) $(RTL_SRCS) sim/tb/ascon_aead_top_tb.sv -o $(SIM_DIR)/sim_aead
	$(VVP) $(SIM_DIR)/sim_aead

# Compile & run full system chip testbench
sim_top: $(WAVE_DIR)
	$(IVERILOG) $(INC_DIRS) $(TOP_SRCS) sim/tb/ascon_top_tb.sv -o $(SIM_DIR)/sim_top
	$(VVP) $(SIM_DIR)/sim_top

# Run all simulations
sim: sim_aead sim_top

# Open GTKWave for AEAD core
wave_aead: sim_aead
	$(GTKWAVE) $(WAVE_DIR)/ascon_aead_top.vcd &

# Open GTKWave for Full Chip Top
wave_top: sim_top
	$(GTKWAVE) $(WAVE_DIR)/ascon_top.vcd &

# Comprehensive Verification Suite (Functionality, Corner Cases, Timing & Latency)
verify_rtl: $(WAVE_DIR)
	$(IVERILOG) $(INC_DIRS) $(TOP_SRCS) sim/tb/ascon_verification_suite.sv -o $(SIM_DIR)/sim_verify
	$(VVP) $(SIM_DIR)/sim_verify

wave_verify: verify_rtl
	$(GTKWAVE) $(WAVE_DIR)/ascon_verification.vcd $(WAVE_DIR)/ascon_verification.gtkw &

# Synthesis targets with Yosys
SYNTH_DIR = synth

synth_intel:
	yosys -s $(SYNTH_DIR)/synth_intel.ys

synth_core:
	yosys -s $(SYNTH_DIR)/synth_core.ys

synth_tamper:
	yosys -s $(SYNTH_DIR)/synth_tamper.ys

synth_puf:
	yosys -s $(SYNTH_DIR)/synth_puf.ys

synth_report:
	python3 $(SYNTH_DIR)/report_utilization.py

synth: synth_report

clean:
	rm -f $(SIM_DIR)/sim_aead $(SIM_DIR)/sim_top
	rm -f $(WAVE_DIR)/*.vcd

.PHONY: all sim sim_aead sim_top wave_aead wave_top verify_rtl wave_verify synth synth_intel synth_core synth_tamper synth_puf synth_report clean


