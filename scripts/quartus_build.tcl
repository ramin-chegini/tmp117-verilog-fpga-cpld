# From project root:
# TMP117_FAMILY="MAX 10" TMP117_DEVICE=<exact-part> TMP117_PINS=/absolute/board_pins.tcl quartus_sh -t scripts/quartus_build.tcl
# Select a family actually supported by your installed Quartus version.
package require ::quartus::project
package require ::quartus::flow
foreach key {TMP117_FAMILY TMP117_DEVICE TMP117_PINS} {
  if {![info exists ::env($key)]} {error "Set $key for your board"}
}
if {![file isfile $::env(TMP117_PINS)]} {error "Board pin script missing"}
project_new tmp117 -overwrite
set_global_assignment -name FAMILY $::env(TMP117_FAMILY)
set_global_assignment -name DEVICE $::env(TMP117_DEVICE)
set_global_assignment -name TOP_LEVEL_ENTITY tmp117_top
set_global_assignment -name PROJECT_OUTPUT_DIRECTORY build/quartus
foreach f [glob rtl/*.v] {set_global_assignment -name VERILOG_FILE $f}
set_global_assignment -name SDC_FILE constraints/timing.sdc
# Pin script must set real locations and I/O voltage for every exposed port.
source $::env(TMP117_PINS)
export_assignments
execute_flow -compile
project_close
