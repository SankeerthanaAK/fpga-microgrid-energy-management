`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Project : Distributed Renewable Energy Management System
// Module : node_health_monitor
//
// Description:
// Top level node health monitoring module.
//
// Instantiates:
// • Solar Checker
// • Battery Checker
// • Load Checker
//////////////////////////////////////////////////////////////////////////////////

module node_health_monitor(

input clk,
input rst,

//------------------------------------------------
// Solar
//------------------------------------------------

input solar_online,

input [15:0] solar_voltage,
input [15:0] solar_current,
input [15:0] solar_power,
input [15:0] solar_power_prev,
input [15:0] solar_timestamp,
input [7:0] solar_status,

//------------------------------------------------
// Battery
//------------------------------------------------

input battery_online,

input [15:0] battery_voltage,
input [15:0] battery_current,
input [15:0] battery_power,
input [15:0] battery_power_prev,
input [15:0] battery_timestamp,
input [7:0] battery_status,

//------------------------------------------------
// Load
//------------------------------------------------

input load_online,

input [15:0] load_voltage,
input [15:0] load_current,
input [15:0] load_power,
input [15:0] load_power_prev,
input [15:0] load_timestamp,
input [7:0] load_status,

//------------------------------------------------

output solar_health,
output battery_health,
output load_health,

output system_health,

output reg [15:0] fault_counter

);

//------------------------------------------------
// Internal Fault Signals
//------------------------------------------------

wire solar_fault;
wire battery_fault;
wire load_fault;

wire [3:0] solar_fault_code;
wire [3:0] battery_fault_code;
wire [3:0] load_fault_code;

//------------------------------------------------
// Solar Checker
//------------------------------------------------

node_checker SOLAR(

.clk(clk),
.rst(rst),

.node_online(solar_online),

.voltage(solar_voltage),
.current(solar_current),

.power(solar_power),
.previous_power(solar_power_prev),

.timestamp(solar_timestamp),

.status(solar_status),

.healthy(solar_health),

.fault_code(solar_fault_code),

.fault_detected(solar_fault)

);

//------------------------------------------------
// Battery Checker
//------------------------------------------------

node_checker BATTERY(

.clk(clk),
.rst(rst),

.node_online(battery_online),

.voltage(battery_voltage),
.current(battery_current),

.power(battery_power),
.previous_power(battery_power_prev),

.timestamp(battery_timestamp),

.status(battery_status),

.healthy(battery_health),

.fault_code(battery_fault_code),

.fault_detected(battery_fault)

);

//------------------------------------------------
// Load Checker
//------------------------------------------------

node_checker LOAD(

.clk(clk),
.rst(rst),

.node_online(load_online),

.voltage(load_voltage),
.current(load_current),

.power(load_power),
.previous_power(load_power_prev),

.timestamp(load_timestamp),

.status(load_status),

.healthy(load_health),

.fault_code(load_fault_code),

.fault_detected(load_fault)

);

//------------------------------------------------

assign system_health =

solar_health &&
battery_health &&
load_health;

//------------------------------------------------

always @(posedge clk or posedge rst)

begin

if(rst)

fault_counter<=0;

else if(solar_fault || battery_fault || load_fault)

fault_counter<=fault_counter+1;

end

endmodule
