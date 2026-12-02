`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Project : Distributed Renewable Energy Management System
// Module  : fault_priority
//
// Description:
// Determines the highest-priority fault when multiple faults occur.
//
// Features:
// • Fault prioritization
// • Fault coding
// • Shutdown request
// • Relay lock
// • Emergency request
//////////////////////////////////////////////////////////////////////////////////

module fault_priority(

input clk,
input rst,

//--------------------------------------------------
// Fault Inputs
//--------------------------------------------------

input short_circuit,
input over_current,
input over_voltage,
input node_failure,
input communication_failure,
input low_battery,
input energy_deficit,

//--------------------------------------------------
// Outputs
//--------------------------------------------------

output reg [2:0] highest_fault,

output reg [3:0] fault_code,

output reg shutdown,

output reg relay_lock,

output reg emergency_request

);

//--------------------------------------------------
// Fault Codes
//--------------------------------------------------

localparam NO_FAULT      = 4'd0;
localparam SHORT_FAULT   = 4'd1;
localparam CURRENT_FAULT = 4'd2;
localparam VOLT_FAULT    = 4'd3;
localparam NODE_FAULT    = 4'd4;
localparam COMM_FAULT    = 4'd5;
localparam BATTERY_FAULT = 4'd6;
localparam ENERGY_FAULT  = 4'd7;

//--------------------------------------------------

always @(posedge clk or posedge rst)

begin

if(rst)

begin

highest_fault <= 0;

fault_code <= NO_FAULT;

shutdown <= 0;

relay_lock <= 0;

emergency_request <= 0;

end

else

begin

shutdown <= 0;

relay_lock <= 0;

emergency_request <= 0;

//--------------------------------------------------
// Highest Priority First
//--------------------------------------------------

if(short_circuit)

begin

highest_fault <= 3'd1;

fault_code <= SHORT_FAULT;

shutdown <= 1;

relay_lock <= 1;

emergency_request <= 1;

end

else if(over_current)

begin

highest_fault <= 3'd2;

fault_code <= CURRENT_FAULT;

shutdown <= 1;

relay_lock <= 1;

end

else if(over_voltage)

begin

highest_fault <= 3'd3;

fault_code <= VOLT_FAULT;

shutdown <= 1;

end

else if(node_failure)

begin

highest_fault <= 3'd4;

fault_code <= NODE_FAULT;

emergency_request <= 1;

end

else if(communication_failure)

begin

highest_fault <= 3'd5;

fault_code <= COMM_FAULT;

end

else if(low_battery)

begin

highest_fault <= 3'd6;

fault_code <= BATTERY_FAULT;

end

else if(energy_deficit)

begin

highest_fault <= 3'd7;

fault_code <= ENERGY_FAULT;

end

else

begin

highest_fault <= 0;

fault_code <= NO_FAULT;

end

end

end

endmodule
