`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Project : Distributed Renewable Energy Management System
// Module  : status_led
//
// Description:
// Controls system status LEDs.
//
// Features:
// • Green LED for Normal Operation
// • Yellow LED for Warning
// • Red LED for Fault/Emergency
// • Blue LED for Communication Status
//////////////////////////////////////////////////////////////////////////////////

module status_led(

input clk,
input rst,

//--------------------------------------------------
// Inputs
//--------------------------------------------------

input warning,
input system_fault,
input emergency_active,

input communication_ok,
input node_failure,

//--------------------------------------------------
// Outputs
//--------------------------------------------------

output reg led_green,
output reg led_yellow,
output reg led_red,
output reg led_blue

);

//--------------------------------------------------
// Blink Generator
//--------------------------------------------------

reg [23:0] blink_counter;

always @(posedge clk or posedge rst)

begin

if(rst)

blink_counter <= 24'd0;

else

blink_counter <= blink_counter + 1;

end

wire blink_fast = blink_counter[20];
wire blink_slow = blink_counter[22];

//--------------------------------------------------
// LED Controller
//--------------------------------------------------

always @(posedge clk or posedge rst)

begin

if(rst)

begin

led_green <= 0;
led_yellow <= 0;
led_red <= 0;
led_blue <= 0;

end

else

begin

//------------------------------------------
// Default
//------------------------------------------

led_green <= 0;
led_yellow <= 0;
led_red <= 0;
led_blue <= 0;

//------------------------------------------
// Communication LED
// FIX: blue = all supervised nodes online and talking (solid), off otherwise.
//------------------------------------------

if(communication_ok && !node_failure)

led_blue <= 1;

else

led_blue <= 0;

//------------------------------------------
// Emergency
//------------------------------------------

if(emergency_active)

begin

led_red <= 1;
// FIX: blue keeps its own meaning during an emergency (it used to flicker
// at ~60 Hz here, which just looked "on").

end

//------------------------------------------
// Fault
//------------------------------------------

else if(system_fault)

begin

led_red <= blink_fast;

end

//------------------------------------------
// Warning
//------------------------------------------

else if(warning)

begin

led_green <= 1;
led_yellow <= blink_slow;

end

//------------------------------------------
// Normal
//------------------------------------------

else

begin

led_green <= 1;

end

end

end

endmodule

