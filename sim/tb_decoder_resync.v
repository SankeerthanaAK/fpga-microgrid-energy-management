`timescale 1ns/1ps
// Unit test for packet_decoder's inter-byte timeout.
// 1) a packet that loses its last 4 bytes, then a complete packet:
//    with the timeout the complete packet must be decoded correctly.
// 2) a normal back-to-back packet still decodes.
module tb_decoder_resync;
reg clk=0; always #4 clk=~clk;
reg rst=1; reg [7:0] rx_byte=0; reg rx_valid=0;
wire pr; wire [7:0] id; wire [15:0] v,c,p,e,crc; wire [7:0] st;
packet_decoder #(.INTERBYTE_TIMEOUT(2000)) dut(   // sim: 16 us instead of 2 ms
 .clk(clk),.rst(rst),.rx_byte(rx_byte),.rx_valid(rx_valid),.packet_received(pr),
 .node_id(id),.voltage(v),.current(c),.power(p),.energy(e),.status(st),.received_crc(crc),
 .debug_count(),.debug_state());
task byte_in(input [7:0] b); begin @(posedge clk); rx_byte<=b; rx_valid<=1; @(posedge clk); rx_valid<=0; repeat(100) @(posedge clk); end endtask
task packet(input [7:0] nid, input [15:0] volt, input integer nbytes); integer k; reg [7:0] pk[0:12]; begin
  pk[0]=8'hAA; pk[1]=nid; pk[2]=volt[15:8]; pk[3]=volt[7:0]; pk[4]=0; pk[5]=200; pk[6]=0; pk[7]=100;
  pk[8]=0; pk[9]=8; pk[10]=1; pk[11]=8'h12; pk[12]=8'h34;
  for(k=0;k<nbytes;k=k+1) byte_in(pk[k]); end endtask
integer ok=0;
always @(posedge clk) if(pr) begin
  $display("%0t ns  packet_received: id=%0d voltage=%0d crc=%h", $time, id, v, crc);
  if(id==3 && v==500 && crc==16'h1234) ok=ok+1; end
initial begin
  #50 rst=0;
  $display("---- truncated packet (9 of 13 bytes), then a gap");
  packet(8'h03, 16'd999, 9);
  repeat(3000) @(posedge clk);                   // gap longer than the timeout
  $display("---- complete packet (id 3, 5.00 V)");
  packet(8'h03, 16'd500, 13);
  $display("---- second complete packet");
  packet(8'h03, 16'd500, 13);
  repeat(50) @(posedge clk);
  $display("---- done: %0d of 2 good packets decoded correctly (must be 2)", ok);
  $finish;
end
endmodule
