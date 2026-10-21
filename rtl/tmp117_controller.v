`timescale 1ns/1ps
module tmp117_controller #(
    parameter integer CLK_HZ=50000000,
    parameter integer I2C_HZ=100000,
    parameter [6:0] DEVICE_ADDR=7'h48,
    parameter integer POWERUP_CYCLES=CLK_HZ/100, // 10ms, rails must be stable
    parameter integer CONVERSION_CYCLES=CLK_HZ, // 1s after config
    parameter integer POLL_CYCLES=CLK_HZ,
    parameter integer TIMEOUT_CYCLES=CLK_HZ/100
)(
    input wire clk, input wire rst,
    input wire scl_i, input wire sda_i,
    output wire scl_low, output wire sda_low,
    output reg signed [15:0] temperature_raw,
    output reg temperature_valid, // one clk pulse; raw holds last good sample
    output reg configured, output wire busy,
    output reg [1:0] last_error,
    output reg error_pulse
);
    function integer bits_for;
      input integer n; integer v;
      begin v=n-1; bits_for=0;
        while(v>0) begin bits_for=bits_for+1; v=v>>1; end
        if(bits_for<1) bits_for=1;
      end
    endfunction
    localparam integer MAX_A=(POWERUP_CYCLES>CONVERSION_CYCLES)?POWERUP_CYCLES:CONVERSION_CYCLES;
    localparam integer MAX_N=(MAX_A>POLL_CYCLES)?MAX_A:POLL_CYCLES;
    localparam POWER=0, CONFIG_START=1, CONFIG_WAIT=2, CONVERT=3,
      READ_START=4, READ_WAIT=5, DELAY=6;
    reg [2:0] state;
    reg [bits_for(MAX_N)-1:0] count;
    reg start, rd;
    wire done; wire [1:0] error; wire [15:0] data;
    i2c_reg16_master #(.CLK_HZ(CLK_HZ),.I2C_HZ(I2C_HZ),
      .TIMEOUT_CYCLES(TIMEOUT_CYCLES)) bus (
      .clk(clk),.rst(rst),.start(start),.read_not_write(rd),
      .device_addr(DEVICE_ADDR),.reg_addr(rd?8'h00:8'h01),
      .write_data(16'h0220),.read_data(data),.busy(busy),.done(done),.error(error),
      .scl_i(scl_i),.sda_i(sda_i),.scl_low(scl_low),.sda_low(sda_low));
    always @(posedge clk) begin
      if(rst) begin
        state<=POWER; count<=0; start<=0; rd<=0;
        temperature_raw<=0; temperature_valid<=0; configured<=0;
        last_error<=0; error_pulse<=0;
      end else begin
        start<=0; temperature_valid<=0; error_pulse<=0;
        case(state)
          POWER: if(count==POWERUP_CYCLES-1) begin count<=0; state<=CONFIG_START; end
                 else count<=count+1'b1;
          CONFIG_START: begin rd<=0; start<=1; state<=CONFIG_WAIT; end
          CONFIG_WAIT: if(done) begin
            count<=0; last_error<=error;
            if(error!=0) begin error_pulse<=1; configured<=0; state<=DELAY; end
            else begin configured<=1; state<=CONVERT; end
          end
          CONVERT: if(count==CONVERSION_CYCLES-1) begin count<=0; state<=READ_START; end
                   else count<=count+1'b1;
          READ_START: begin rd<=1; start<=1; state<=READ_WAIT; end
          READ_WAIT: if(done) begin
            count<=0; last_error<=error; state<=DELAY;
            if(error!=0) begin error_pulse<=1; configured<=0; end
            else begin temperature_raw<=data; temperature_valid<=1; end
          end
          DELAY: if(count==POLL_CYCLES-1) begin
              count<=0; if(configured) state<=READ_START; else state<=CONFIG_START;
            end else count<=count+1'b1;
          default: begin state<=POWER; count<=0; configured<=0; end
        endcase
      end
    end
endmodule
