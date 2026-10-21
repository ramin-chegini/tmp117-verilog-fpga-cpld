`timescale 1ns/1ps
// Verilog-2001. Single-master I2C, 8-bit register pointer, 16-bit big-endian data.
// All logic runs on clk. No internal tri-states: connect *_low at top-level pads.
module i2c_reg16_master #(
    parameter integer CLK_HZ = 50000000,
    parameter integer I2C_HZ = 100000,
    parameter integer TIMEOUT_CYCLES = CLK_HZ/100 // 10ms without progress
)(
    input wire clk, input wire rst,
    input wire start, input wire read_not_write,
    input wire [6:0] device_addr, input wire [7:0] reg_addr,
    input wire [15:0] write_data,
    output reg [15:0] read_data,
    output reg busy, output reg done,
    output reg [1:0] error, // 0 OK, 1 NACK, 2 bus/stretch timeout
    input wire scl_i, input wire sda_i,
    output reg scl_low, output reg sda_low
);
    function integer bits_for;
        input integer n; integer v;
        begin v=n-1; bits_for=0;
            while(v>0) begin bits_for=bits_for+1; v=v>>1; end
            if(bits_for<1) bits_for=1;
        end
    endfunction
    // Half-period ceiling prevents exceeding requested bus frequency.
    localparam integer Q=(CLK_HZ+2*I2C_HZ-1)/(2*I2C_HZ);
    localparam IDLE=0, FREE=1, START_HOLD=2,
      TX_SETUP=3, TX_LOW=4, TX_RISE=5, TX_HIGH=6,
      ACK_SETUP=7, ACK_LOW=8, ACK_RISE=9, ACK_HIGH=10,
      RESTART_SETUP=11, RESTART_LOW=12, RESTART_RISE=13, RESTART_HIGH=14,
      RX_SETUP=15, RX_LOW=16, RX_RISE=17, RX_HIGH=18,
      MACK_SETUP=19, MACK_LOW=20, MACK_RISE=21, MACK_HIGH=22,
      STOP_SETUP=23, STOP_LOW=24, STOP_RISE=25, STOP_HIGH=26,
      STOP_RELEASE=27, COMPLETE=28;
    reg [4:0] state;
    reg [bits_for(Q)-1:0] timer;
    reg [bits_for(TIMEOUT_CYCLES)-1:0] watchdog;
    reg [7:0] tx, pointer;
    reg [15:0] payload, rx;
    reg [6:0] address;
    reg rd, second;
    reg [2:0] bit_index;
    reg [2:0] stage;
    (* ASYNC_REG = "TRUE" *) reg [1:0] scl_sync, sda_sync;
    wire scl=scl_sync[1], sda=sda_sync[1];
    wire tick=(timer==Q-1);
    wire waiting=(state==FREE && !(scl && sda)) ||
      ((state==TX_RISE || state==ACK_RISE || state==RESTART_RISE ||
        state==RX_RISE || state==MACK_RISE || state==STOP_RISE) && !scl);

    always @(posedge clk) begin
        if(rst) begin scl_sync<=3; sda_sync<=3; end
        else begin scl_sync<={scl_sync[0],scl_i}; sda_sync<={sda_sync[0],sda_i}; end
    end
    always @(posedge clk) begin
        if(rst) begin
            state<=IDLE; timer<=0; watchdog<=0; busy<=0; done<=0;
            error<=0; scl_low<=0; sda_low<=0; read_data<=0;
            tx<=0; pointer<=0; payload<=0; rx<=0; address<=0;
            rd<=0; second<=0; bit_index<=7; stage<=0;
        end else begin
            done<=0;
            if(waiting) begin
                timer<=0;
                if(watchdog==TIMEOUT_CYCLES-1) begin
                    // A stuck clock cannot support a STOP. Release both pads.
                    error<=2; scl_low<=0; sda_low<=0;
                    state<=COMPLETE; watchdog<=0;
                end else watchdog<=watchdog+1'b1;
            end else begin
                watchdog<=0;
                if(tick) timer<=0; else timer<=timer+1'b1;
                case(state)
                  IDLE: begin
                    timer<=0; scl_low<=0; sda_low<=0;
                    if(start) begin
                        busy<=1; error<=0; address<=device_addr;
                        pointer<=reg_addr; payload<=write_data; rd<=read_not_write;
                        tx<={device_addr,1'b0}; stage<=0; rx<=0;
                        second<=0; bit_index<=7; state<=FREE;
                    end
                  end
                  FREE: if(tick) begin sda_low<=1; state<=START_HOLD; end
                  START_HOLD: if(tick) begin scl_low<=1; state<=TX_SETUP; end
                  TX_SETUP: begin sda_low<=~tx[bit_index]; timer<=0; state<=TX_LOW; end
                  TX_LOW: if(tick) begin scl_low<=0; state<=TX_RISE; end
                  TX_RISE: begin timer<=0; state<=TX_HIGH; end
                  TX_HIGH: if(tick) begin
                    scl_low<=1;
                    if(bit_index==0) state<=ACK_SETUP;
                    else begin bit_index<=bit_index-1'b1; state<=TX_SETUP; end
                  end
                  ACK_SETUP: begin sda_low<=0; timer<=0; state<=ACK_LOW; end
                  ACK_LOW: if(tick) begin scl_low<=0; state<=ACK_RISE; end
                  ACK_RISE: begin timer<=0; state<=ACK_HIGH; end
                  ACK_HIGH: if(tick) begin
                    scl_low<=1; bit_index<=7;
                    if(sda) begin error<=1; state<=STOP_SETUP; end
                    else case(stage)
                      0: begin tx<=pointer; stage<=1; state<=TX_SETUP; end
                      1: if(rd) state<=RESTART_SETUP;
                         else begin tx<=payload[15:8]; stage<=2; state<=TX_SETUP; end
                      2: begin tx<=payload[7:0]; stage<=3; state<=TX_SETUP; end
                      3: state<=STOP_SETUP;
                      4: state<=RX_SETUP;
                      default: state<=STOP_SETUP;
                    endcase
                  end
                  RESTART_SETUP: begin sda_low<=0; timer<=0; state<=RESTART_LOW; end
                  RESTART_LOW: if(tick) begin scl_low<=0; state<=RESTART_RISE; end
                  RESTART_RISE: begin timer<=0; state<=RESTART_HIGH; end
                  RESTART_HIGH: if(tick) begin
                    sda_low<=1; tx<={address,1'b1}; stage<=4; state<=START_HOLD;
                  end
                  RX_SETUP: begin sda_low<=0; timer<=0; state<=RX_LOW; end
                  RX_LOW: if(tick) begin scl_low<=0; state<=RX_RISE; end
                  RX_RISE: begin timer<=0; state<=RX_HIGH; end
                  RX_HIGH: if(tick) begin
                    rx<={rx[14:0],sda}; scl_low<=1;
                    if(bit_index==0) state<=MACK_SETUP;
                    else begin bit_index<=bit_index-1'b1; state<=RX_SETUP; end
                  end
                  MACK_SETUP: begin sda_low<=!second; timer<=0; state<=MACK_LOW; end
                  MACK_LOW: if(tick) begin scl_low<=0; state<=MACK_RISE; end
                  MACK_RISE: begin timer<=0; state<=MACK_HIGH; end
                  MACK_HIGH: if(tick) begin
                    scl_low<=1;
                    if(second) begin read_data<=rx; state<=STOP_SETUP; end
                    else begin second<=1; bit_index<=7; state<=RX_SETUP; end
                  end
                  STOP_SETUP: begin sda_low<=1; timer<=0; state<=STOP_LOW; end
                  STOP_LOW: if(tick) begin scl_low<=0; state<=STOP_RISE; end
                  STOP_RISE: begin timer<=0; state<=STOP_HIGH; end
                  STOP_HIGH: if(tick) begin sda_low<=0; state<=STOP_RELEASE; end
                  STOP_RELEASE: if(tick) state<=COMPLETE;
                  COMPLETE: begin busy<=0; done<=1; state<=IDLE; timer<=0; end
                  default: begin state<=IDLE; scl_low<=0; sda_low<=0; busy<=0; end
                endcase
            end
        end
    end
endmodule
