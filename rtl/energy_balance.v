`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Project : Distributed Renewable Energy Management System
// Module  : energy_balance
//
// Description:
// Determines the overall energy status of the microgrid.
//
// Features:
// • Energy Margin
// • Battery Requirement
// • Charging / Discharging
// • Renewable Mode
// • Emergency Mode
// • Operating Mode
//////////////////////////////////////////////////////////////////////////////////

module energy_balance(

input clk,
input rst,

//----------------------------------------------------
// Inputs
//----------------------------------------------------

input [47:0] solar_energy,
input [47:0] battery_energy,
input [47:0] load_energy,

input [47:0] total_generated_energy,
input [47:0] total_consumed_energy,

input energy_deficit,
input energy_surplus,

//----------------------------------------------------
// Outputs
//----------------------------------------------------

output reg [47:0] energy_margin,

output reg battery_required,

output reg charging_mode,
output reg discharging_mode,

output reg renewable_mode,

output reg emergency_mode,

output reg low_battery,

output reg energy_balanced,

output reg [1:0] operating_mode

);

//----------------------------------------------------
// Parameters
//----------------------------------------------------

parameter LOW_BATTERY_LIMIT = 48'd500;

parameter EMERGENCY_LIMIT = 48'd100;

//----------------------------------------------------

always @(posedge clk or posedge rst)

begin

if(rst)

begin

energy_margin<=0;

battery_required<=0;

charging_mode<=0;
discharging_mode<=0;

renewable_mode<=0;

emergency_mode<=0;

low_battery<=0;

energy_balanced<=0;

operating_mode<=2'b00;

end

else

begin

//----------------------------------------------------
// Default
//----------------------------------------------------

battery_required<=0;

charging_mode<=0;

discharging_mode<=0;

renewable_mode<=0;

emergency_mode<=0;

low_battery<=0;

energy_balanced<=0;

//----------------------------------------------------
// Margin
//----------------------------------------------------

if(total_generated_energy>=total_consumed_energy)

energy_margin<=
total_generated_energy-total_consumed_energy;

else

energy_margin<=
total_consumed_energy-total_generated_energy;

//----------------------------------------------------
// Energy Balanced
//----------------------------------------------------

energy_balanced<=
(total_generated_energy>=total_consumed_energy);

//----------------------------------------------------
// Renewable Mode
//----------------------------------------------------

if(solar_energy>=load_energy)

renewable_mode<=1;

//----------------------------------------------------
// Charging Mode
//----------------------------------------------------

if(energy_surplus)

begin

charging_mode<=1;

operating_mode<=2'b01;

end

//----------------------------------------------------
// Discharging Mode
//----------------------------------------------------

else if(energy_deficit)

begin

battery_required<=1;

discharging_mode<=1;

operating_mode<=2'b10;

end

//----------------------------------------------------
// Low Battery
//----------------------------------------------------

if(battery_energy<=LOW_BATTERY_LIMIT)

low_battery<=1;

//----------------------------------------------------
// Emergency Mode
//----------------------------------------------------

if(battery_energy<=EMERGENCY_LIMIT && energy_deficit)

begin

emergency_mode<=1;

operating_mode<=2'b11;

end

//----------------------------------------------------
// Normal Mode
//----------------------------------------------------

if(!energy_deficit && !energy_surplus)

operating_mode<=2'b00;

end

end

endmodule
