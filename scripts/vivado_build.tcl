# From project root:
# TMP117_PART=xc7a35tcpg236-1 TMP117_PINS=/absolute/board_pins.xdc vivado -mode batch -source scripts/vivado_build.tcl
# PART above is an invocation example, not a selected target board.
foreach key {TMP117_PART TMP117_PINS} {
  if {![info exists ::env($key)]} {error "Set $key for your board"}
}
if {![file isfile $::env(TMP117_PINS)]} {error "Board XDC missing"}
file mkdir build/vivado
read_verilog [glob rtl/*.v]
read_xdc constraints/timing.xdc
read_xdc $::env(TMP117_PINS)
synth_design -top tmp117_top -part $::env(TMP117_PART)
opt_design
place_design
route_design
report_utilization -file build/vivado/utilization.rpt
report_timing_summary -file build/vivado/timing.rpt
report_drc -file build/vivado/drc.rpt
write_checkpoint -force build/vivado/routed.dcp
write_bitstream -force build/vivado/tmp117.bit
