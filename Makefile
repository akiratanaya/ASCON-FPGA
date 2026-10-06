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

clean:
	rm -f $(SIM_DIR)/sim_aead $(SIM_DIR)/sim_top
	rm -f $(WAVE_DIR)/*.vcd

.PHONY: all sim sim_aead sim_top wave_aead wave_top clean
