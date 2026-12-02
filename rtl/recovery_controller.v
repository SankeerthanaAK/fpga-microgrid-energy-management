`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Project : Distributed Renewable Energy Management System
// Module  : recovery_controller
//
// Description:
// Controls safe recovery after a fault condition.
//
// Features:
// • Waits for all faults to clear
// • Stabilization delay
// • Manual reset support
// • Safe relay restoration
//////////////////////////////////////////////////////////////////////////////////

module recovery_controller(

input clk,
input rst,

//--------------------------------------------------
// Inputs
//--------------------------------------------------

input system_fault,
input trip_relay,

input node_failure,
input communication_failure,

input over_voltage,
input over_current,
input short_circuit,

input manual_reset,

//--------------------------------------------------
// Outputs
//--------------------------------------------------

output reg recovery_enable,
output reg restore_relays,
output reg system_ready,
output reg recovery_complete,

output reg [2:0] recovery_state

);

//--------------------------------------------------
// FSM States
//--------------------------------------------------

localparam NORMAL      = 3'd0;
localparam FAULT       = 3'd1;
localparam WAIT_STABLE = 3'd2;
localparam RESTORE     = 3'd3;

//--------------------------------------------------
// Stability Counter
//--------------------------------------------------

parameter STABLE_COUNT = 10;

reg [3:0] counter;

//--------------------------------------------------

always @(posedge clk or posedge rst)

begin

if(rst)

begin

recovery_enable <= 0;
restore_relays <= 0;
system_ready <= 1;
recovery_complete <= 0;

recovery_state <= NORMAL;

counter <= 0;

end

else

begin

recovery_complete <= 0;

case(recovery_state)

//--------------------------------------------

NORMAL:

begin

system_ready <= 1;

restore_relays <= 0;

recovery_enable <= 0;

counter <= 0;

if(system_fault || trip_relay)

recovery_state <= FAULT;

end

//--------------------------------------------

FAULT:

begin

system_ready <= 0;

restore_relays <= 0;

recovery_enable <= 0;

if(!system_fault &&
   !node_failure &&
   !communication_failure &&
   !over_voltage &&
   !over_current &&
   !short_circuit &&
   manual_reset)

recovery_state <= WAIT_STABLE;

end

//--------------------------------------------

WAIT_STABLE:

begin

if(counter < STABLE_COUNT)

counter <= counter + 1;

else

recovery_state <= RESTORE;

end

//--------------------------------------------

RESTORE:

begin

recovery_enable <= 1;

restore_relays <= 1;

system_ready <= 1;

recovery_complete <= 1;

counter <= 0;

recovery_state <= NORMAL;

end

default:

recovery_state <= NORMAL;

endcase

end

end

endmodule
