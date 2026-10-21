`timescale 1ns/1ps
module tb_i2c_reg16_master;
    reg test_passed=0;
    reg clk=0; always #50 clk=~clk; // 10MHz
    reg rst=1, start=0, rd=0;
    reg [6:0] address=7'h48;
    reg [7:0] pointer=1;
    reg [15:0] payload=16'h0220, sample=16'h0c80;
    tri1 scl, sda;
    wire scl_low, sda_low, busy, done;
    wire [1:0] error; wire [15:0] result;
    reg stretch=0, stuck_sda=0, enabled=1;
    integer nack_at=-1;
    wire [15:0] cfg; wire [31:0] writes, reads;
    assign scl=(scl_low || stretch)?1'b0:1'bz;
    assign sda=(sda_low || stuck_sda)?1'b0:1'bz;
    i2c_reg16_master #(.CLK_HZ(10000000),.I2C_HZ(100000),.TIMEOUT_CYCLES(2000)) dut (
      .clk(clk),.rst(rst),.start(start),.read_not_write(rd),.device_addr(address),
      .reg_addr(pointer),.write_data(payload),.read_data(result),.busy(busy),
      .done(done),.error(error),.scl_i(scl),.sda_i(sda),.scl_low(scl_low),.sda_low(sda_low));
    tmp117_model sensor(.scl(scl),.sda(sda),.sample_raw(sample),.enabled(enabled),
      .nack_at(nack_at),.config_value(cfg),.writes(writes),.reads(reads));
    task run_command;
      input mode; input [1:0] expected_error;
      begin
        @(negedge clk); rd=mode; pointer=mode?0:1; start=1;
        @(negedge clk); start=0;
        @(posedge done); #1;
        if(error!==expected_error) $fatal(1,"error expected %d got %d",expected_error,error);
        if(busy!==0) $fatal(1,"busy did not clear");
        @(negedge clk); #10000;
      end
    endtask
    task check_read;
      input [15:0] value;
      begin sample=value; run_command(1,0);
        if(result!==value) $fatal(1,"read expected %h got %h",value,result);
      end
    endtask
    integer i;
    initial begin
      $dumpfile("build/i2c.vcd"); $dumpvars(0,tb_i2c_reg16_master);
      #1000; @(negedge clk); rst=0; #1000;
      run_command(0,0);
      if(cfg!==16'h0220 || writes!=1) $fatal(1,"configuration write failed");
      check_read(16'h0c80); check_read(16'hf380); check_read(16'h0000);
      check_read(16'hffff); check_read(16'h0010); check_read(16'h4b00);
      $display("PASS positive/negative/zero/fractional temperature and byte order");
      for(i=0;i<4;i=i+1) begin nack_at=i; run_command(0,1); end
      for(i=0;i<3;i=i+1) begin nack_at=i; run_command(1,1); end
      nack_at=-1;
      address=7'h49; run_command(0,1); address=7'h48;
      enabled=0; run_command(1,1); enabled=1;
      $display("PASS NACK at every transmitted byte and wrong/missing address");
      fork
        begin run_command(1,0); if(result!==sample) $fatal(1,"stretch corrupted data"); end
        begin @(negedge scl); stretch=1; #30000; stretch=0; end
      join
      $display("PASS finite clock stretching");
      stretch=1; #1000; run_command(1,2); stretch=0; #10000;
      enabled=0; stuck_sda=1; #1000; run_command(1,2); stuck_sda=0; #10000; enabled=1;
      check_read(16'h1234);
      $display("PASS stuck SCL/SDA timeout and recovery after line release");
      fork
        begin run_command(1,0); end
        begin
          @(negedge scl); #20000; @(negedge clk); rst=1;
          #1000; if(scl_low || sda_low || busy) $fatal(1,"reset did not release bus");
          $display("PASS reset during active transfer");
          test_passed=1;
          $display("ALL MASTER TESTS PASSED"); $finish;
        end
      join
    end
    initial begin #30000000; $fatal(1,"test watchdog expired"); end
endmodule
