`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Project : Distributed Renewable Energy Management System
// Module  : protection_controller
//
// Description:
// Central protection controller.
//
// Receives all fault signals and decides the
// overall protection action.
//////////////////////////////////////////////////////////////////////////////////

module protection_controller(

input clk,
input rst,

//--------------------------------------------------
// Voltage Protection
//--------------------------------------------------

input warning_voltage,
input critical_voltage,

//--------------------------------------------------
// Current Protection
//--------------------------------------------------

input warning_current,
input over_current,
input short_circuit,

//--------------------------------------------------
// Communication
//--------------------------------------------------

input node_failure,
input communication_failure,

//--------------------------------------------------

input emergency_request,

//--------------------------------------------------
// Outputs
//--------------------------------------------------

output reg trip_relay,

output reg buzzer_enable,

output reg warning_led,

output reg system_fault,

output reg dashboard_alarm,

output reg allow_recovery,

output reg [1:0] fault_level

);

//--------------------------------------------------

localparam NORMAL   = 2'd0;
localparam WARNING  = 2'd1;
localparam MAJOR    = 2'd2;
localparam CRITICAL = 2'd3;

//--------------------------------------------------

always @(posedge clk or posedge rst)

begin

if(rst)

begin

trip_relay <= 0;

buzzer_enable <= 0;

warning_led <= 0;

system_fault <= 0;

dashboard_alarm <= 0;

allow_recovery <= 0;

fault_level <= NORMAL;

end

else

begin

//--------------------------------------------
// Default
//--------------------------------------------

trip_relay <= 0;

buzzer_enable <= 0;

warning_led <= 0;

system_fault <= 0;

dashboard_alarm <= 0;

allow_recovery <= 1;

fault_level <= NORMAL;

//--------------------------------------------
// Warning
//--------------------------------------------

if(warning_voltage || warning_current)

begin

warning_led <= 1;

fault_level <= WARNING;

end

//--------------------------------------------
// Major Fault
//--------------------------------------------

if(node_failure ||
   communication_failure ||
   over_current)

begin

trip_relay <= 1;

buzzer_enable <= 1;

system_fault <= 1;

dashboard_alarm <= 1;

allow_recovery <= 0;

fault_level <= MAJOR;

end

//--------------------------------------------
// Critical Fault
//--------------------------------------------

if(short_circuit ||
   critical_voltage ||
   emergency_request)

begin

trip_relay <= 1;

buzzer_enable <= 1;

warning_led <= 1;

system_fault <= 1;

dashboard_alarm <= 1;

allow_recovery <= 0;

fault_level <= CRITICAL;

end

end
end
endmodule
