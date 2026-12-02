`timescale 1ns/1ps
// Bring-up testbench: one ESP32 node on the solar UART, real 115200 baud frames, real CRC16-CCITT.
module tb_single_node;
// sim-only: shrink the 3 s watchdog to 3 ms
defparam dut.u_timeout_manager.TIMEOUT_LIMIT = 32'd375_000;
defparam dut.NODE_MASK     = 3'b001;   // only the solar node exists in this test
reg clk=0; always #4 clk=~clk;            // 125 MHz
reg manual_reset=1, manual_emergency=0;
reg solar_rx=1;
wire relay1,relay2,relay3,buzzer,lg,ly,lr,lb, t1,t2,t3;
distributed_microgrid_top dut(.clk(clk),.rst(1'b0),
 .solar_uart_rx(solar_rx),.solar_uart_tx(t1),
 .battery_uart_rx(1'b1),.battery_uart_tx(t2),
 .load_uart_rx(1'b1),.load_uart_tx(t3),
 .manual_reset(manual_reset),.manual_emergency(manual_emergency),
 .relay1(relay1),.relay2(relay2),.relay3(relay3),.buzzer(buzzer),
 .led_green(lg),.led_yellow(ly),.led_red(lr),.led_blue(lb));

localparam BIT = 8680; // ns per bit @115200
task send_byte(input [7:0] b); integer i; begin
  solar_rx=0; #BIT; for(i=0;i<8;i=i+1) begin solar_rx=b[i]; #BIT; end solar_rx=1; #BIT; end endtask

function [15:0] crc_upd(input [15:0] c, input [7:0] d); integer i; reg [15:0] x; begin
  x = c ^ {d,8'h00}; for(i=0;i<8;i=i+1) x = x[15] ? (x<<1)^16'h1021 : (x<<1); crc_upd=x; end endfunction

task send_packet(input [7:0] id, input [15:0] v, input [15:0] c, input [15:0] p, input [15:0] e, input [7:0] st);
 reg [15:0] crc; begin
  crc=16'hFFFF; crc=crc_upd(crc,id); crc=crc_upd(crc,v[15:8]); crc=crc_upd(crc,v[7:0]);
  crc=crc_upd(crc,c[15:8]); crc=crc_upd(crc,c[7:0]); crc=crc_upd(crc,p[15:8]); crc=crc_upd(crc,p[7:0]);
  crc=crc_upd(crc,e[15:8]); crc=crc_upd(crc,e[7:0]); crc=crc_upd(crc,st);
  send_byte(8'hAA); send_byte(id); send_byte(v[15:8]); send_byte(v[7:0]); send_byte(c[15:8]); send_byte(c[7:0]);
  send_byte(p[15:8]); send_byte(p[7:0]); send_byte(e[15:8]); send_byte(e[7:0]); send_byte(st);
  send_byte(crc[15:8]); send_byte(crc[7:0]);
 end endtask

// event logging
always @(posedge clk) begin
  if(dut.solar_packet_received) $display("%8t ns  packet_received id=%0d V=%0d I=%0d P=%0d st=%h rxcrc=%h", $time, dut.solar_node_id, dut.solar_voltage_data, dut.solar_current_data, dut.solar_power_data, dut.solar_status, dut.solar_received_crc);
  if(dut.solar_crc_valid)   $display("%8t ns  crc_valid", $time);
  if(dut.solar_crc_error)   $display("%8t ns  CRC_ERROR calc=%h", $time, dut.solar_calculated_crc);
  if(dut.solar_packet_valid)$display("%8t ns  packet_valid -> DB write", $time);
  if(dut.solar_validation_error)$display("%8t ns  VALIDATION_ERROR", $time);
end
// edge-logging of key control signals
reg [15:0] prev = 0;
wire [15:0] mon = {dut.node_fault, dut.communication_timeout, dut.emergency_active, dut.trip_relay,
                   dut.system_fault, dut.low_battery, dut.recovery_enable, relay1, relay2, relay3,
                   lg, ly, lr, buzzer, 2'b00};
always @(posedge clk) if(mon!==prev) begin prev<=mon;
  $display("%8t ns  node_fault=%b comm_timeout=%b emerg=%b trip=%b sys_fault=%b low_batt=%b | relays=%b%b%b | G%bY%bR%b buzz=%b | LD3(blue)=%b",
   $time, mon[15],mon[14],mon[13],mon[12],mon[11],mon[10],mon[8],mon[7],mon[6],mon[5],mon[4],mon[3],mon[2],lb); end

initial begin
  #200 manual_reset=0;
  $display("---- reset released");
  #20000;
  $display("---- packet 1: node 1, status 0x01");
  send_packet(8'h01, 16'd12, 16'd2, 16'd24, 16'd100, 8'h01);
  #500000;
  $display("---- packet 2: node 1, status 0x01");
  send_packet(8'h01, 16'd12, 16'd2, 16'd24, 16'd101, 8'h01);
  $display("---- ESP32 goes silent for 5 ms (> 3 ms sim watchdog)");
  #5000000;
  $display("---- packet 3: node comes back");
  send_packet(8'h01, 16'd12, 16'd2, 16'd24, 16'd102, 8'h01);
  #300000;
  $display("---- press manual_emergency (BTN0) for 2 us");
  manual_emergency=1; #2000 manual_emergency=0;
  #300000;
  $display("---- packet 4 while in emergency");
  send_packet(8'h01, 16'd12, 16'd2, 16'd24, 16'd103, 8'h01);
  #300000;
  $display("---- press manual_reset (BTN1) to clear emergency");
  manual_reset=1; #2000 manual_reset=0;
  #20000;
  send_packet(8'h01, 16'd12, 16'd2, 16'd24, 16'd104, 8'h01);
  #300000;
  $finish;
end
endmodule
