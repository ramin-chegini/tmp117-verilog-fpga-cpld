`timescale 1ns/1ps
// Portable pad wrapper. Only this module contains tri-state assignments.
module tmp117_top #(
    parameter integer CLK_HZ=50000000,
    parameter integer I2C_HZ=100000,
    parameter [6:0] DEVICE_ADDR=7'h48,
    parameter integer POWERUP_CYCLES=CLK_HZ/100,
    parameter integer CONVERSION_CYCLES=CLK_HZ,
    parameter integer POLL_CYCLES=CLK_HZ,
    parameter integer TIMEOUT_CYCLES=CLK_HZ/100
)(
    input wire clk, input wire reset_n,
    inout wire scl, inout wire sda,
    output wire signed [15:0] temperature_raw,
    output wire temperature_valid, output wire configured,
    output wire busy, output wire [1:0] last_error, output wire error_pulse
);
    (* ASYNC_REG = "TRUE" *) reg [1:0] reset_sync;
    always @(posedge clk or negedge reset_n)
      if(!reset_n) reset_sync<=2'b11;
      else reset_sync<={reset_sync[0],1'b0};
    wire scl_low, sda_low;
    assign scl=scl_low?1'b0:1'bz;
    assign sda=sda_low?1'b0:1'bz;
    tmp117_controller #(.CLK_HZ(CLK_HZ),.I2C_HZ(I2C_HZ),.DEVICE_ADDR(DEVICE_ADDR),
      .POWERUP_CYCLES(POWERUP_CYCLES),.CONVERSION_CYCLES(CONVERSION_CYCLES),
      .POLL_CYCLES(POLL_CYCLES),.TIMEOUT_CYCLES(TIMEOUT_CYCLES)) core (
      .clk(clk),.rst(reset_sync[1]),.scl_i(scl),.sda_i(sda),
      .scl_low(scl_low),.sda_low(sda_low),.temperature_raw(temperature_raw),
      .temperature_valid(temperature_valid),.configured(configured),.busy(busy),
      .last_error(last_error),.error_pulse(error_pulse));
endmodule
