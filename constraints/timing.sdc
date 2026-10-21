# TEMPLATE: default 50MHz; change with RTL CLK_HZ.
create_clock -name sys_clk -period 20.000 [get_ports {clk}]
derive_clock_uncertainty
set_false_path -from [get_ports {scl sda reset_n}]
# Add output delay constraints for the actual consumer of raw/status outputs.
