`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Project : Distributed Renewable Energy Management System
// Module  : node_failure
//
// Description:
// Monitors communication health of distributed ESP32 nodes.
//
// Features:
// • Heartbeat monitoring
// • Packet validation
// • CRC validation
// • Timeout detection
// • Automatic recovery
//////////////////////////////////////////////////////////////////////////////////

module node_failure(

input clk,
input rst,

//--------------------------------------------------
// Communication Inputs
//--------------------------------------------------

input heartbeat,
input packet_valid,
input crc_valid,
input node_timeout,

//--------------------------------------------------
// Outputs
//--------------------------------------------------

output reg node_failure,

output reg communication_failure,

output reg node_recovered,

output reg [1:0] node_status

);

//--------------------------------------------------
// States
//--------------------------------------------------

localparam NORMAL       = 2'd0;
localparam WAIT_TIMEOUT = 2'd1;
localparam FAILED       = 2'd2;
localparam RECOVERY     = 2'd3;

//--------------------------------------------------

always @(posedge clk or posedge rst)

begin

if(rst)

begin

node_failure <= 0;
communication_failure <= 0;
node_recovered <= 0;
node_status <= NORMAL;

end

else

begin

node_recovered <= 0;

case(node_status)
// FIX: heartbeat/packet_valid/crc_valid are 1-clock pulses and are
// pipelined (T, T+1, T+2), so the old "!heartbeat -> failed" and
// "heartbeat && packet_valid && crc_valid -> recover" tests could never
// work. Failure is now driven by the timeout manager, recovery by the
// next validated packet.
NORMAL:
begin
node_failure <= 0;
communication_failure <= 0;
if(node_timeout)
node_status <= FAILED;
end
WAIT_TIMEOUT:
node_status <= NORMAL;   // unused state, kept for encoding compatibility
FAILED:
begin
node_failure <= 1;
communication_failure <= 1;
// FIX: recover when the timeout manager reports no silent node.
// (Recovering on packet_valid let ANY node's packet clear the fault for
// a clock while another node was still silent.)
if(!node_timeout)
node_status <= RECOVERY;
end
RECOVERY:
begin
node_failure <= 0;
communication_failure <= 0;
node_recovered <= 1;
node_status <= NORMAL;
end
default:
node_status <= NORMAL;
endcase

end

end

endmodule
