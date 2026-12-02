`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Project : Distributed Renewable Energy Management System
// Module  : load_priority_engine
//
// Description:
// Intelligent Load Scheduling Engine
//
// Features:
// • Priority-based load scheduling
// • Automatic load shedding
// • Automatic load restoration
// • Emergency operation
// • Battery saving mode
//////////////////////////////////////////////////////////////////////////////////

module load_priority_engine(

input clk,
input rst,

//----------------------------------------------------
// System Status
//----------------------------------------------------

input energy_balanced,
input battery_required,
input emergency_mode,
input low_battery,

input [47:0] energy_margin,

//----------------------------------------------------
// Outputs
//----------------------------------------------------

output reg critical_enable,
output reg medium_enable,
output reg low_enable,

output reg load_shedding,

output reg [2:0] priority_level

);

//----------------------------------------------------
// Priority States
//----------------------------------------------------

localparam ALL_LOADS       = 3'd0;
localparam SHED_LOW        = 3'd1;
localparam SHED_MEDIUM     = 3'd2;
localparam CRITICAL_ONLY   = 3'd3;
localparam RESTORE         = 3'd4;

//----------------------------------------------------

always @(posedge clk or posedge rst)

begin

    if(rst)

    begin

        critical_enable <= 0;
        medium_enable   <= 0;
        low_enable      <= 0;

        load_shedding   <= 0;

        priority_level  <= ALL_LOADS;

    end

    else

    begin

        //---------------------------------------------
        // Default
        //---------------------------------------------

        critical_enable <= 1'b1;
        medium_enable   <= 1'b1;
        low_enable      <= 1'b1;

        load_shedding   <= 0;

        priority_level  <= ALL_LOADS;

        //---------------------------------------------
        // Emergency Mode
        //---------------------------------------------

        if(emergency_mode)

        begin

            critical_enable <= 1'b1;
            medium_enable   <= 1'b0;
            low_enable      <= 1'b0;

            priority_level  <= CRITICAL_ONLY;

            load_shedding   <= 1'b1;

        end

        //---------------------------------------------
        // Low Battery
        //---------------------------------------------

        else if(low_battery)

        begin

            critical_enable <= 1'b1;
            medium_enable   <= 1'b1;
            low_enable      <= 1'b0;

            priority_level  <= SHED_LOW;

            load_shedding   <= 1'b1;

        end

        //---------------------------------------------
        // Energy Deficit
        //---------------------------------------------

        else if(!energy_balanced)

        begin

            critical_enable <= 1'b1;
            medium_enable   <= 1'b1;
            low_enable      <= 1'b0;

            priority_level  <= SHED_LOW;

            load_shedding   <= 1'b1;

            // FIX: was "< 100", which shed the medium load on a SMALL deficit
            // and kept it on a LARGE one. Deficit >= 1.00 W -> shed medium too.
            if(energy_margin >= 48'd100)

            begin

                medium_enable <= 1'b0;

                priority_level <= SHED_MEDIUM;

            end

        end

        //---------------------------------------------
        // Normal
        //---------------------------------------------

        else

        begin

            critical_enable <= 1'b1;
            medium_enable   <= 1'b1;
            low_enable      <= 1'b1;

            priority_level  <= RESTORE;

        end

    end

end

endmodule
