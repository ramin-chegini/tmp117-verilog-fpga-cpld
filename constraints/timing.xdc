# TEMPLATE: default 50MHz. Match both this period and CLK_HZ to your oscillator.
create_clock -name sys_clk -period 20.000 [get_ports clk]
# These are asynchronous inputs; two-flop synchronizers are in the RTL.
set_false_path -from [get_ports {scl sda reset_n}]
# COMPLETE board_pins.xdc separately: PACKAGE_PIN, IOSTANDARD, output timing.
# External pull-ups are mandatory on SCL and SDA. Do not enable a strong pull-up.
# temperature_raw/status timing depends on the consuming interface.
