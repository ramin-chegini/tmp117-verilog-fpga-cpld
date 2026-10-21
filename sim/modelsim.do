# Run from project root: vsim -c -do sim/modelsim.do
onerror {quit -code 1}
# Both $finish and $fatal stop the simulation. Resume the script, then require
# the explicit success flag so a failed test cannot produce a successful exit.
onbreak {resume}
file mkdir build
if {![file isdirectory work]} {vlib work}
vlog rtl/i2c_reg16_master.v rtl/tmp117_controller.v rtl/tmp117_top.v
vlog -sv sim/tmp117_model.v sim/tb_i2c_reg16_master.v sim/tb_tmp117_top.v
foreach bench {tb_i2c_reg16_master tb_tmp117_top} {
    vsim -voptargs=+acc -onfinish stop work.$bench
    run -all
    if {[examine -radix unsigned /$bench/test_passed] != 1} {
        puts "FAILED: $bench did not complete successfully"
        quit -code 1
    }
    quit -sim
}
quit -code 0
