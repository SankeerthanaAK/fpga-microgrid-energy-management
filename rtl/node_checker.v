`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Project : Distributed Renewable Energy Management System
// Module  : node_checker
//
// Description:
// Generic node health checker.
// Used for Solar, Battery and Load nodes.
//////////////////////////////////////////////////////////////////////////////////

module node_checker(

    input clk,
    input rst,

    //-----------------------------
    // Communication
    //-----------------------------

    input node_online,

    //-----------------------------
    // Measurements
    //-----------------------------

    input [15:0] voltage,
    input [15:0] current,
    input [15:0] power,
    input [15:0] previous_power,

    input [15:0] timestamp,
    input [7:0] status,

    //-----------------------------
    // Outputs
    //-----------------------------

    output reg healthy,
    output reg [3:0] fault_code,
    output reg fault_detected

);

//--------------------------------------------------
// Fault Codes
//--------------------------------------------------

localparam HEALTHY      = 4'd0;
localparam COMM_FAULT   = 4'd1;
localparam OVER_VOLTAGE = 4'd2;
localparam UNDER_VOLTAGE= 4'd3;
localparam OVER_CURRENT = 4'd4;
localparam POWER_CHANGE = 4'd5;
localparam STALE_DATA   = 4'd6;
localparam SENSOR_FAULT = 4'd7;

//--------------------------------------------------
// Thresholds
//--------------------------------------------------

// FIX: limits in the ESP32 packet units (V x100, A x1000, W x100).
// The old values (60 / 10 / 20 / 50) assumed plain volts and amps, so every
// node read as faulty. These only feed the health bits in the status frame.
parameter MAX_VOLTAGE = 16'd1500;     // 15.00 V
parameter MIN_VOLTAGE = 16'd300;      //  3.00 V
parameter MAX_CURRENT = 16'd2000;     //  2.000 A (magnitude)
parameter POWER_THRESHOLD = 16'd500;  //  5.00 W jump between two packets
parameter MAX_TIMESTAMP = 16'd50000;

//--------------------------------------------------

// FIX: current and power are signed (battery discharging is negative);
// compare magnitudes so a discharging battery is not flagged as over-current.
wire [15:0] i_mag  = current[15]        ? (~current + 16'd1)        : current;
wire [15:0] p_mag  = power[15]          ? (~power + 16'd1)          : power;
wire [15:0] pp_mag = previous_power[15] ? (~previous_power + 16'd1) : previous_power;
wire [16:0] p_hi   = {1'b0, p_mag}  + POWER_THRESHOLD;
wire [16:0] pp_hi  = {1'b0, pp_mag} + POWER_THRESHOLD;

always @(*)

begin

healthy = 1'b1;
fault_detected = 1'b0;
fault_code = HEALTHY;

//----------------------------------------------

if(!node_online)

begin

healthy = 0;
fault_detected = 1;
fault_code = COMM_FAULT;

end

else if(voltage > MAX_VOLTAGE)

begin

healthy = 0;
fault_detected = 1;
fault_code = OVER_VOLTAGE;

end

else if(voltage < MIN_VOLTAGE)

begin

healthy = 0;
fault_detected = 1;
fault_code = UNDER_VOLTAGE;

end

else if(i_mag > MAX_CURRENT)

begin

healthy = 0;
fault_detected = 1;
fault_code = OVER_CURRENT;

end

else if(

({1'b0, p_mag} > pp_hi)

||

({1'b0, pp_mag} > p_hi)

)

begin

healthy = 0;
fault_detected = 1;
fault_code = POWER_CHANGE;

end

else if(timestamp > MAX_TIMESTAMP)

begin

healthy = 0;
fault_detected = 1;
fault_code = STALE_DATA;

end

else if(status != 8'h01)

begin

healthy = 0;
fault_detected = 1;
fault_code = SENSOR_FAULT;

end

end

endmodule
