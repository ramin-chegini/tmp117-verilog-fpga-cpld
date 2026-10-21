`timescale 1ns/1ps
// Behavioral protocol model only: configuration write and temperature read.
// Conversion physics, EEPROM, ALERT and analog rise times are not modeled.
module tmp117_model #(parameter [6:0] ADDRESS=7'h48)(
    inout wire scl, inout wire sda,
    input wire [15:0] sample_raw,
    input wire enabled,
    input integer nack_at, // -1 none; 0 address-W,1 pointer,2 data-MSB/address-R,3 LSB
    output reg [15:0] config_value,
    output integer writes, output integer reads
);
    reg drive_low;
    reg [7:0] a, p, hi, lo;
    reg [15:0] snapshot;
    reg accepted;
    assign sda=drive_low?1'b0:1'bz;
    task wait_start;
      begin : seek
        forever begin @(negedge sda); if(scl===1'b1 && enabled) disable seek; end
      end
    endtask
    task wait_stop;
      begin : seek
        forever begin @(posedge sda); if(scl===1'b1) disable seek; end
      end
    endtask
    task receive;
      output [7:0] value; integer i;
      begin for(i=7;i>=0;i=i-1) begin @(posedge scl); value[i]=sda; end end
    endtask
    task acknowledge;
      input integer index; input match;
      begin
        accepted=enabled && match && nack_at!=index;
        @(negedge scl); drive_low=accepted;
        @(posedge scl); @(negedge scl); drive_low=0;
      end
    endtask
    task transmit;
      input [7:0] value; input expected_ack; integer i; reg actual_ack;
      begin
        // Entry occurs at the falling edge following slave/master ACK.
        for(i=7;i>=0;i=i-1) begin
          drive_low=~value[i]; @(posedge scl); @(negedge scl);
        end
        drive_low=0; @(posedge scl); actual_ack=~sda;
        if(actual_ack!==expected_ack) $fatal(1,"Master ACK/NACK sequence incorrect");
        @(negedge scl);
      end
    endtask
    initial begin
      drive_low=0; config_value=0; writes=0; reads=0;
      forever begin : transaction
        wait_start;
        receive(a); acknowledge(0,a=={ADDRESS,1'b0});
        if(!accepted) begin wait_stop; disable transaction; end
        receive(p); acknowledge(1,1'b1);
        if(!accepted) begin wait_stop; disable transaction; end
        if(p==8'h01) begin
          receive(hi); acknowledge(2,1'b1);
          if(!accepted) begin wait_stop; disable transaction; end
          receive(lo); acknowledge(3,1'b1);
          if(accepted) begin config_value={hi,lo}; writes=writes+1; end
          wait_stop;
        end else if(p==8'h00) begin
          wait_start; // required repeated START
          receive(a); acknowledge(2,a=={ADDRESS,1'b1});
          if(!accepted) begin wait_stop; disable transaction; end
          snapshot=sample_raw;
          transmit(snapshot[15:8],1'b1); transmit(snapshot[7:0],1'b0);
          reads=reads+1; wait_stop;
        end else $fatal(1,"Unexpected register pointer %h",p);
      end
    end
endmodule
