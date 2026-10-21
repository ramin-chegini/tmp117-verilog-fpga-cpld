IVERILOG ?= iverilog
VVP ?= vvp
YOSYS ?= yosys
RTL = rtl/i2c_reg16_master.v rtl/tmp117_controller.v rtl/tmp117_top.v
.PHONY: all sim synth clean
all: sim
build:
	mkdir -p build
sim: build
	$(IVERILOG) -g2005-sv -Wall -s tb_i2c_reg16_master -o build/master.vvp $(RTL) sim/tmp117_model.v sim/tb_i2c_reg16_master.v
	$(VVP) build/master.vvp
	$(IVERILOG) -g2005-sv -Wall -s tb_tmp117_top -o build/top.vvp $(RTL) sim/tmp117_model.v sim/tb_tmp117_top.v
	$(VVP) build/top.vvp
synth: build
	$(YOSYS) -l build/yosys.log scripts/synth.ys
clean:
	rm -rf build
