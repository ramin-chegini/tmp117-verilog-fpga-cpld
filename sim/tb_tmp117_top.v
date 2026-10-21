`timescale 1ns/1ps
module tb_tmp117_top;
    reg test_passed=0;
    reg clk=0; always #50 clk=~clk;
    reg reset_n=0;
    tri1 scl,sda;
    wire signed [15:0] raw;
    wire valid, configured, busy, error_pulse;
    wire [1:0] error;
    reg [15:0] sample=16'h0c80;
    reg enabled=1; integer nack_at=0;
    wire [15:0] cfg; wire [31:0] writes,reads;
    // Delays shortened for protocol simulation only; hardware defaults are longer.
    tmp117_top #(.CLK_HZ(10000000),.POWERUP_CYCLES(100),
      .CONVERSION_CYCLES(200),.POLL_CYCLES(300),.TIMEOUT_CYCLES(2000)) dut (
      .clk(clk),.reset_n(reset_n),.scl(scl),.sda(sda),.temperature_raw(raw),
      .temperature_valid(valid),.configured(configured),.busy(busy),
      .last_error(error),.error_pulse(error_pulse));
    tmp117_model sensor(.scl(scl),.sda(sda),.sample_raw(sample),.enabled(enabled),
      .nack_at(nack_at),.config_value(cfg),.writes(writes),.reads(reads));
    reg previous_valid=0; reg signed [15:0] old_raw=0;
    always @(negedge clk) if(reset_n) begin
      if(valid && previous_valid) $fatal(1,"valid wider than one clock");
      if(!valid && raw!==old_raw) $fatal(1,"raw changed without valid");
      previous_valid=valid; old_raw=raw;
    end
    task expect_sample;
      input [15:0] value;
      begin @(posedge valid); #1;
        if(raw!==value || error!=0 || !configured) $fatal(1,"top-level sample mismatch");
      end
    endtask
    initial begin
      $dumpfile("build/tmp117.vcd"); $dumpvars(0,tb_tmp117_top);
      #1000; reset_n=1;
      @(posedge error_pulse); #1;
      if(error!=1 || configured || raw!=0) $fatal(1,"initial config failure handling");
      nack_at=-1;
      expect_sample(16'h0c80);
      if(cfg!==16'h0220 || writes!=1) $fatal(1,"configuration not sent");
      sample=16'hf380; expect_sample(16'hf380);
      enabled=0; @(posedge error_pulse); #1;
      if(error!=1 || configured || raw!==16'hf380) $fatal(1,"read error handling");
      enabled=1; sample=16'h0010; expect_sample(16'h0010);
      if(writes<2) $fatal(1,"sensor was not reconfigured after read error");
      $display("PASS startup/config retry, periodic signed samples, valid pulse, read-error recovery");
      test_passed=1;
      $display("ALL TOP TESTS PASSED"); $finish;
    end
    initial begin #20000000; $fatal(1,"top test watchdog expired"); end
endmodule
