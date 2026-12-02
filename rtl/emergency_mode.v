`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Project : Distributed Renewable Energy Management System
// Module  : emergency_mode
//
// Description:
// Handles emergency operating conditions.
//
// Features:
// • Multi-source emergency detection
// • Critical load operation
// • Emergency alarm
// • Recovery handling
//////////////////////////////////////////////////////////////////////////////////

module emergency_mode(

input clk,
input rst,

//----------------------------------------------------
// Emergency Inputs
//----------------------------------------------------

input low_battery,
input over_voltage,
input over_current,
input node_failure,
input communication_failure,
input manual_emergency,

//----------------------------------------------------
// Outputs
//----------------------------------------------------

output reg emergency_active,

output reg critical_only,

output reg emergency_buzzer,

output reg emergency_led,

output reg recovery_ready,

output reg [2:0] emergency_state

);

//----------------------------------------------------
// FSM States
//----------------------------------------------------

localparam NORMAL        = 3'd0;
localparam DETECT        = 3'd1;
localparam ISOLATE       = 3'd2;
localparam ALARM         = 3'd3;
localparam WAIT_RECOVERY = 3'd4;

//----------------------------------------------------

always @(posedge clk or posedge rst)

begin

if(rst)

begin

emergency_active <= 0;
critical_only <= 0;
emergency_buzzer <= 0;
emergency_led <= 0;
recovery_ready <= 0;

emergency_state <= NORMAL;

end

else

begin

case(emergency_state)

NORMAL:

begin

emergency_active <= 0;
critical_only <= 0;
emergency_buzzer <= 0;
emergency_led <= 0;
recovery_ready <= 0;

if(low_battery ||
   over_voltage ||
   over_current ||
   node_failure ||
   communication_failure ||
   manual_emergency)

emergency_state <= DETECT;

end

//----------------------------------------------------

DETECT:

begin

emergency_active <= 1;

critical_only <= 1;

emergency_state <= ISOLATE;

end

//----------------------------------------------------

ISOLATE:

begin

critical_only <= 1;

emergency_state <= ALARM;

end

//----------------------------------------------------

ALARM:

begin

emergency_buzzer <= 1;

emergency_led <= ~emergency_led;

if(!(low_battery ||
     over_voltage ||
     over_current ||
     node_failure ||
     communication_failure ||
     manual_emergency))

emergency_state <= WAIT_RECOVERY;

end

//----------------------------------------------------

WAIT_RECOVERY:

begin

recovery_ready <= 1;

emergency_buzzer <= 0;

emergency_led <= 0;

emergency_active <= 0;

critical_only <= 0;

emergency_state <= NORMAL;

end

default:

emergency_state <= NORMAL;

endcase

end

end

endmodule
