`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Project : Distributed Renewable Energy Management System
// Module  : buzzer_driver
//
// Description:
// Distinct audible patterns so the fault class can be told apart by ear.
// Drives a 5 V active buzzer through an NPN transistor (1 = sound).
//
//   critical_fault  (hard trip: E-stop, short, over-current, over-voltage)
//                     -> CONTINUOUS tone
//   emergency_active / major_fault  (soft: node lost, low battery)
//                     -> FAST beeps, ~3.7 per second
//   warning         (voltage/current near limit)
//                     -> one SHORT beep (~134 ms) every ~2.15 s
//   none            -> silent
//
// FIX: the old patterns toggled at ~60 Hz (major) and ~7 Hz (warning),
// which sound like a rough buzz, and emergency/critical were identical.
//
// Timing at 125 MHz (counter bit N toggles every 2^N clocks):
//   FAST_BIT = 24 : 2^24 clocks = 134 ms on, 134 ms off  (~3.7 beeps/s)
//   SLOW_BIT = 27 : beep while counter[27:24] == 0 -> 134 ms every 2.15 s
// The testbench overrides these with small values to keep simulation short.
//////////////////////////////////////////////////////////////////////////////////

module buzzer_driver #(
    parameter integer FAST_BIT = 24,
    parameter integer SLOW_BIT = 27
)(
    input clk,
    input rst,

    input warning,
    input major_fault,
    input critical_fault,
    input emergency_active,

    output reg buzzer
);

reg [SLOW_BIT:0] counter;

always @(posedge clk or posedge rst)
begin
    if (rst)
        counter <= 0;
    else
        counter <= counter + 1'b1;
end

// fast beep: on during one half of each FAST_BIT period
wire fast_beep  = counter[FAST_BIT];
// slow beep: on only while the top bits above FAST_BIT are all zero
wire slow_beep  = (counter[SLOW_BIT:FAST_BIT] == 0);

always @(posedge clk or posedge rst)
begin
    if (rst)
        buzzer <= 1'b0;
    else if (critical_fault)
        buzzer <= 1'b1;                 // continuous
    else if (emergency_active || major_fault)
        buzzer <= fast_beep;            // fast beeps
    else if (warning)
        buzzer <= slow_beep;            // short beep every ~2 s
    else
        buzzer <= 1'b0;                 // silent
end

endmodule
