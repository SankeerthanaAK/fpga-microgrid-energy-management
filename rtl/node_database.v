`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Project : Distributed Renewable Energy Management System
// Module  : node_database
//
// Description:
// Stores current and previous measurements received from all nodes.
//
// Features:
// - Current Measurements
// - Previous Measurements
// - Timestamp
// - Status
// - Data Valid Flag
// - Update Counter
//////////////////////////////////////////////////////////////////////////////////

module node_database(

    input clk,
    input rst,

    input packet_valid,

    input [7:0] node_id,

    input [15:0] voltage,
    input [15:0] current,
    input [15:0] power,

    input [7:0] status,

    input [15:0] timestamp,

    //--------------------------------------------------------
    // Solar Node
    //--------------------------------------------------------

    output reg [15:0] solar_voltage,
    output reg [15:0] solar_voltage_prev,

    output reg [15:0] solar_current,
    output reg [15:0] solar_current_prev,

    output reg [15:0] solar_power,
    output reg [15:0] solar_power_prev,

    output reg [7:0] solar_status,
    output reg [15:0] solar_timestamp,

    output reg solar_data_valid,

    output reg [15:0] solar_updates,

    //--------------------------------------------------------
    // Battery Node
    //--------------------------------------------------------

    output reg [15:0] battery_voltage,
    output reg [15:0] battery_voltage_prev,

    output reg [15:0] battery_current,
    output reg [15:0] battery_current_prev,

    output reg [15:0] battery_power,
    output reg [15:0] battery_power_prev,

    output reg [7:0] battery_status,
    output reg [15:0] battery_timestamp,

    output reg battery_data_valid,

    output reg [15:0] battery_updates,

    //--------------------------------------------------------
    // Load Node
    //--------------------------------------------------------

    output reg [15:0] load_voltage,
    output reg [15:0] load_voltage_prev,

    output reg [15:0] load_current,
    output reg [15:0] load_current_prev,

    output reg [15:0] load_power,
    output reg [15:0] load_power_prev,

    output reg [7:0] load_status,
    output reg [15:0] load_timestamp,

    output reg load_data_valid,

    output reg [15:0] load_updates

);

//------------------------------------------------------------
// Node IDs
//------------------------------------------------------------

localparam SOLAR_NODE   = 8'h01;
localparam BATTERY_NODE = 8'h02;
localparam LOAD_NODE    = 8'h03;

//------------------------------------------------------------
// Database
//------------------------------------------------------------

always @(posedge clk or posedge rst)

begin

if(rst)

begin

//------------------------------------------------------------
// Solar
//------------------------------------------------------------

solar_voltage<=0;
solar_voltage_prev<=0;

solar_current<=0;
solar_current_prev<=0;

solar_power<=0;
solar_power_prev<=0;

solar_status<=0;
solar_timestamp<=0;

solar_data_valid<=0;
solar_updates<=0;

//------------------------------------------------------------
// Battery
//------------------------------------------------------------

battery_voltage<=0;
battery_voltage_prev<=0;

battery_current<=0;
battery_current_prev<=0;

battery_power<=0;
battery_power_prev<=0;

battery_status<=0;
battery_timestamp<=0;

battery_data_valid<=0;
battery_updates<=0;

//------------------------------------------------------------
// Load
//------------------------------------------------------------

load_voltage<=0;
load_voltage_prev<=0;

load_current<=0;
load_current_prev<=0;

load_power<=0;
load_power_prev<=0;

load_status<=0;
load_timestamp<=0;

load_data_valid<=0;
load_updates<=0;

end

//------------------------------------------------------------

else if(packet_valid)

begin

case(node_id)

//============================================================
// Solar
//============================================================

SOLAR_NODE:

begin

solar_voltage_prev<=solar_voltage;
solar_current_prev<=solar_current;
solar_power_prev<=solar_power;

solar_voltage<=voltage;
solar_current<=current;
solar_power<=power;

solar_status<=status;
solar_timestamp<=timestamp;

solar_data_valid<=1'b1;

solar_updates<=solar_updates+1;

end

//============================================================
// Battery
//============================================================

BATTERY_NODE:

begin

battery_voltage_prev<=battery_voltage;
battery_current_prev<=battery_current;
battery_power_prev<=battery_power;

battery_voltage<=voltage;
battery_current<=current;
battery_power<=power;

battery_status<=status;
battery_timestamp<=timestamp;

battery_data_valid<=1'b1;

battery_updates<=battery_updates+1;

end

//============================================================
// Load
//============================================================

LOAD_NODE:

begin

load_voltage_prev<=load_voltage;
load_current_prev<=load_current;
load_power_prev<=load_power;

load_voltage<=voltage;
load_current<=current;
load_power<=power;

load_status<=status;
load_timestamp<=timestamp;

load_data_valid<=1'b1;

load_updates<=load_updates+1;

end

default:

begin

end

endcase

end

end

endmodule
