`timescale 1ns/1ps
// Three ESP32 nodes on their own UARTs, values encoded exactly as Solar.ino / Battery.ino / Load.ino.
// Checks the buzzer patterns (sim-scaled: FAST_BIT=4, SLOW_BIT=7, so one
// fast beep = 32 clocks, one slow period = 256 clocks with a 16-clock beep).
// In each state it measures over 2560 clocks: number of beeps + % time on.
// Expected: normal 0/0 %, warning ~10 beeps/~6 %, soft ~80 beeps/50 %,
// hard 0 beeps (one continuous tone)/100 %. Yellow LED must equal buzzer.
module tb_buzzer;
defparam dut.u_timeout_manager.TIMEOUT_LIMIT = 32'd375_000;  // sim only: 3 ms instead of 3 s
defparam dut.NODE_MASK     = 3'b111;
defparam dut.u_buzzer_driver.FAST_BIT = 4;    // sim only
defparam dut.u_buzzer_driver.SLOW_BIT = 7;    // sim only
reg clk=0; always #4 clk=~clk;
reg manual_reset=1, manual_emergency=0;
reg srx=1, brx=1, lrx=1;
wire r1,r2,r3,bz,lg,ly,lr,lb,t1,t2,t3;
distributed_microgrid_top dut(.clk(clk),.rst(1'b0),
 .solar_uart_rx(srx),.solar_uart_tx(t1),.battery_uart_rx(brx),.battery_uart_tx(t2),
 .load_uart_rx(lrx),.load_uart_tx(t3),.manual_reset(manual_reset),.manual_emergency(manual_emergency),
 .relay1(r1),.relay2(r2),.relay3(r3),.buzzer(bz),.led_green(lg),.led_yellow(ly),.led_red(lr),.led_blue(lb));
localparam BIT=8680;
function automatic [15:0] cu(input [15:0] c, input [7:0] d); integer i; reg [15:0] x; begin
  x=c^{d,8'h00}; for(i=0;i<8;i=i+1) x = x[15]?(x<<1)^16'h1021:(x<<1); cu=x; end endfunction
task automatic tx(input integer w, input [7:0] b); integer i; begin
  if(w==0) srx=0; else if(w==1) brx=0; else lrx=0; #BIT;
  for(i=0;i<8;i=i+1) begin if(w==0) srx=b[i]; else if(w==1) brx=b[i]; else lrx=b[i]; #BIT; end
  if(w==0) srx=1; else if(w==1) brx=1; else lrx=1; #BIT; end endtask
task automatic pkt(input integer w, input [7:0] id, input [15:0] v, input [15:0] c, input [15:0] p, input [15:0] e);
  reg [15:0] k; begin
  k=16'hFFFF; k=cu(k,id); k=cu(k,v[15:8]); k=cu(k,v[7:0]); k=cu(k,c[15:8]); k=cu(k,c[7:0]);
  k=cu(k,p[15:8]); k=cu(k,p[7:0]); k=cu(k,e[15:8]); k=cu(k,e[7:0]); k=cu(k,8'h01);
  tx(w,8'hAA); tx(w,id); tx(w,v[15:8]); tx(w,v[7:0]); tx(w,c[15:8]); tx(w,c[7:0]);
  tx(w,p[15:8]); tx(w,p[7:0]); tx(w,e[15:8]); tx(w,e[7:0]); tx(w,8'h01); tx(w,k[15:8]); tx(w,k[7:0]); end endtask

reg [15:0] load_v = 16'd500;          // 5.00 V
reg solar_on=1, battery_on=1, load_on=1;   // 0 = node silent (EN held)
initial begin #30000; forever begin if(solar_on)   pkt(0,8'h01,16'd470,16'd600,16'd282,16'd15);  else #1130000; #400000; end end
initial begin #45000; forever begin if(battery_on) pkt(1,8'h02,16'd411,-16'sd150,-16'sd62,16'd400); else #1130000; #430000; end end
initial begin #60000; forever begin if(load_on)    pkt(2,8'h03,load_v,16'd200,16'd100,16'd8);     else #1130000; #415000; end end

always @(posedge clk)
  if(dut.solar_crc_error|dut.battery_crc_error|dut.load_crc_error|dut.solar_validation_error|dut.battery_validation_error|dut.load_validation_error)
    $display("%0.3f ms  *** CRC/VALIDATION ERROR", $realtime/1e6);

// relay pins are active-low: 0 = relay ON
function [8*14-1:0] rstate(input a, input b, input c);
  rstate = ({a,b,c}==3'b000) ? "ALL ON        " :
           ({a,b,c}==3'b001) ? "SHED LOW      " :
           ({a,b,c}==3'b011) ? "CRITICAL ONLY " :
           ({a,b,c}==3'b111) ? "ALL OFF       " : "OTHER         ";
endfunction
task automatic measure(input [8*30-1:0] label);
  integer i, rises, high, ymis; reg last;
  begin
    rises=0; high=0; ymis=0; last=bz;
    for(i=0;i<2560;i=i+1) begin
      @(posedge clk); #1;
      if(bz && !last) rises=rises+1;
      if(bz) high=high+1;
      if(ly!==bz) ymis=ymis+1;
      last=bz;
    end
    $display("%0.3f ms  %s beeps=%0d  on=%0d%%  yellow_LED_mismatch=%0d  | relays(pins)=%b%b%b red=%b",
             $realtime/1e6, label, rises, (high*100)/2560, ymis, r1,r2,r3, lr);
  end
endtask

initial begin
  #200 manual_reset=0;
  #2000000;  measure("NORMAL   (expect 0 / 0%)    ");
  load_v=16'd1350;  $display("---- load voltage 13.50 V (above 13 V warning, below 15 V trip)");
  #2500000;  measure("WARNING  (expect ~10 / ~6%) ");
  load_v=16'd500;   $display("---- load back to 5.00 V; battery goes silent");
  battery_on=0;
  #4500000;  measure("SOFT     (expect ~80 / 50%) ");
  battery_on=1;     $display("---- battery back");
  #2500000;  measure("NORMAL   (expect 0 / 0%)    ");
  $display("---- press BTN0 (E-stop)"); manual_emergency=1; #2000 manual_emergency=0;
  #200000;   measure("HARD     (expect 0-1 / 100%)");
  $display("---- press BTN1"); manual_reset=1; #2000 manual_reset=0;
  #2000000;  measure("NORMAL   (expect 0 / 0%)    ");
  $display("---- done"); $finish;
end
endmodule
