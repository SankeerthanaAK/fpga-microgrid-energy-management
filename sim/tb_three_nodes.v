`timescale 1ns/1ps
// Three ESP32 nodes on their own UARTs, values encoded exactly as Solar.ino / Battery.ino / Load.ino.
// Checks: normal operation, SOFT emergency (node lost -> critical only),
//         HARD trips (over-voltage, short circuit, manual E-stop -> all off,
//         LATCHED until BTN1 - fix 28), recovery.
module tb_three_nodes;
defparam dut.u_timeout_manager.TIMEOUT_LIMIT = 32'd375_000;  // sim only: 3 ms instead of 3 s
defparam dut.NODE_MASK     = 3'b111;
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
reg [15:0] load_c = 16'd200;          // 0.200 A
integer fails = 0;
reg solar_on=1, battery_on=1, load_on=1;   // 0 = node silent (EN held)
initial begin #30000; forever begin if(solar_on)   pkt(0,8'h01,16'd470,16'd600,16'd282,16'd15);  else #1130000; #400000; end end
initial begin #45000; forever begin if(battery_on) pkt(1,8'h02,16'd411,-16'sd150,-16'sd62,16'd400); else #1130000; #430000; end end
initial begin #60000; forever begin if(load_on)    pkt(2,8'h03,load_v,load_c,16'd100,16'd8);     else #1130000; #415000; end end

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
reg [7:0] prev=8'hFF;
wire [7:0] mon={dut.node_fault,dut.emergency_active,dut.trip_relay,dut.critical_voltage,dut.estop_latched,r1,r2,r3};
always @(posedge clk) if(mon!==prev) begin prev<=mon;
  $display("%0.3f ms  relays(pins)=%b%b%b %s | node_fault=%b emerg=%b trip=%b critV=%b estop=%b | green=%b red=%b",
   $realtime/1e6, r1,r2,r3, rstate(r1,r2,r3), mon[7],mon[6],mon[5],mon[4],mon[3], lg, lr); end

task check(input [2:0] want, input [8*48-1:0] what); begin
  if({r1,r2,r3}===want) $display("%0.3f ms  PASS: %0s", $realtime/1e6, what);
  else begin fails=fails+1; $display("%0.3f ms  FAIL: %0s (relay pins=%b%b%b)", $realtime/1e6, what, r1,r2,r3); end
end endtask
task press_btn1; begin manual_reset=1; #2000 manual_reset=0; end endtask

initial begin
  #200 manual_reset=0;
  #3000000;  $display("---- 3 ms: BATTERY goes silent (EN held) -> expect CRITICAL ONLY"); battery_on=0;
  #5000000;  check(3'b011, "soft emergency: critical only");
             $display("---- 8 ms: battery back -> expect ALL ON (soft faults recover by themselves)"); battery_on=1;
  #3000000;  check(3'b000, "auto recovery after node loss");
             $display("---- 11 ms: load voltage 16.00 V -> expect ALL OFF after the 2nd bad packet"); load_v=16'd1600;
  #5000000;  check(3'b111, "over-voltage trip");
             $display("---- 16 ms: load voltage back to 5.00 V -> expect relays STAY OFF (latched)"); load_v=16'd500;
  #3000000;  check(3'b111, "over-voltage latched after readings normal");
             $display("---- 19 ms: press BTN1 -> expect ALL ON once every node has reported"); press_btn1;
  #3000000;  check(3'b000, "BTN1 clears the over-voltage latch");
             $display("---- 22 ms: ONE load packet at 16.00 V (noise spike) -> must NOT trip");
             @(posedge dut.load_packet_valid); load_v=16'd1600;   // next packet carries the spike
             @(posedge dut.load_packet_valid); load_v=16'd500;    // packet after that is normal
             #2000000;
             $display("---- spike done: over_voltage tripped? critV=%b (must be 0)", dut.critical_voltage);
             check(3'b000, "single spike ignored");
             $display("---- ONE load packet at 3.50 A (short circuit) -> ALL OFF, stays off after current is normal");
             @(posedge dut.load_packet_valid); load_c=16'd3500;
             @(posedge dut.load_packet_valid); load_c=16'd200;
             #3000000;
             check(3'b111, "short circuit latched after current normal");
             $display("---- press BTN1 -> expect ALL ON"); press_btn1;
  #3000000;  check(3'b000, "BTN1 clears the short-circuit latch");
             $display("---- press BTN0 (E-stop) -> expect ALL OFF, latched");             manual_emergency=1; #2000 manual_emergency=0;
  #3000000;  check(3'b111, "E-stop latched");
             $display("---- press BTN1 -> expect ALL ON"); press_btn1;
  #3000000;  check(3'b000, "BTN1 clears the E-stop");
             $display("---- done: %0d failures", fails); $finish;
end
// any trip during the spike window is a failure
reg spike_win=0;
always @(posedge dut.critical_voltage) if($realtime > 22.0e6 && $realtime < 26.5e6) begin fails=fails+1; $display("%0.3f ms  !!! FAIL: spike caused a trip", $realtime/1e6); end
endmodule
