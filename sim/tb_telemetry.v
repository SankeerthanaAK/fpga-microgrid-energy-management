`timescale 1ns/1ps
// Three ESP32 nodes on their own UARTs, values encoded exactly as Solar.ino / Battery.ino / Load.ino.
// Decodes the FPGA status frames on solar_uart_tx (PMODB pin 2) with a UART
// receiver model, checks start/end/checksum, and prints every field.
// Scenario: normal -> battery silent (soft emergency) -> back -> BTN0 -> BTN1.
module tb_telemetry;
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
// all three return lines must carry the same status frames
integer tx_mismatch=0;
always @(posedge clk) if(t1!==t2 || t1!==t3) tx_mismatch=tx_mismatch+1;
// ---------------- UART receiver model on the telemetry line ----------------
reg [7:0] fb [0:17]; integer fi=0; integer frames=0, bad=0;
reg [7:0] rx; integer j;
function [8*7-1:0] nname(input [7:0] id);
  nname = (id==1) ? "SOLAR  " : (id==2) ? "BATTERY" : (id==3) ? "LOAD   " : "???    ";
endfunction
task automatic show_frame; reg [7:0] x; integer q; begin
  x=0; for(q=1;q<=15;q=q+1) x=x^fb[q];
  frames=frames+1;
  if(fb[17]!==8'h5A || fb[16]!==x) begin bad=bad+1;
    $display("%0.3f ms  FRAME ERROR end=%h chk=%h expected=%h", $realtime/1e6, fb[17], fb[16], x); end
  else
    $display("%0.3f ms  %s V=%0d.%02d I=%0d mA P=%0d mW Batt=%0d.%02dWh fault=%0d | relays C/M/L=%b%b%b emerg=%b trip=%b nodefault=%b start=%b estop=%b | health sys=%b L/B/S=%b%b%b online L/B/S=%b%b%b | pkts S/B/L=%0d/%0d/%0d",
      $realtime/1e6, nname(fb[1]), {fb[2],fb[3]}/100, {fb[2],fb[3]}%100, $signed({fb[4],fb[5]}), $signed({fb[6],fb[7]})*10,
      {fb[8],fb[9]}/100, {fb[8],fb[9]}%100, fb[10],
      fb[11][5],fb[11][6],fb[11][7], fb[11][4],fb[11][3],fb[11][2],fb[11][1],fb[11][0],
      fb[12][7], fb[12][6],fb[12][5],fb[12][4], fb[12][2],fb[12][1],fb[12][0], fb[13],fb[14],fb[15]);
end endtask
real last_byte_t = 0.0;
initial forever begin
  @(negedge t1);
  if (($realtime - last_byte_t) > 3*10*BIT) fi=0;   // gap > 3 byte times: resync (e.g. FPGA reset mid-frame)
  #(BIT/2);
  if(t1==0) begin
    for(j=0;j<8;j=j+1) begin #BIT; rx[j]=t1; end
    #BIT;  // stop bit
    last_byte_t = $realtime;
    if(fi==0 && rx!=8'hA5) ; // wait for start byte
    else begin fb[fi]=rx; fi=fi+1; if(fi==18) begin show_frame; fi=0; end end
  end
end

initial begin
  #200 manual_reset=0;
  #4000000;  $display("---- 4 ms: battery goes silent -> expect emerg=1 nodefault=1 fault=4, relays C/M/L=100, online L/B/S=101");  battery_on=0;
  #6000000;  $display("---- 10 ms: battery back"); battery_on=1;
  #5000000;  $display("---- 15 ms: press BTN0 -> expect estop=1 trip=1, relays C/M/L=000"); manual_emergency=1; #2000 manual_emergency=0;
  #5000000;  $display("---- 20 ms: press BTN1 (may cut one frame short; receiver must resync)");  manual_reset=1; #2000 manual_reset=0;
  #5000000;  $display("---- done: %0d frames, %0d bad, TX pins differing on %0d clocks (must be 0)", frames, bad, tx_mismatch); $finish;
end
endmodule
