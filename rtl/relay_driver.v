`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Project : Distributed Renewable Energy Management System
// Module  : relay_driver
//
// Description:
// Controls three relay outputs based on the decisions from the
// Energy Management and Protection subsystems.
//////////////////////////////////////////////////////////////////////////////////

module relay_driver(

input clk,
input rst,

//--------------------------------------------------
// Inputs
//--------------------------------------------------

input critical_enable,
input medium_enable,
input low_enable,

input trip_relay,
input restore_relays,
input emergency_active,

//--------------------------------------------------
// Outputs
//--------------------------------------------------

output reg relay1,
output reg relay2,
output reg relay3,

output reg [2:0] relay_status

);

//--------------------------------------------------

always @(posedge clk or posedge rst)
begin

    if(rst)
    begin

        relay1 <= 0;
        relay2 <= 0;
        relay3 <= 0;

        relay_status <= 3'b000;

    end

    else
    begin

        //--------------------------------------
        // Highest Priority - Trip All Relays
        //--------------------------------------

        if(trip_relay)
        begin

            relay1 <= 0;
            relay2 <= 0;
            relay3 <= 0;

            relay_status <= 3'b000;

        end

        //--------------------------------------
        // Emergency Mode
        //--------------------------------------

        else if(emergency_active)
        begin

            relay1 <= 1;
            relay2 <= 0;
            relay3 <= 0;

            relay_status <= 3'b001;

        end

        //--------------------------------------
        // Restore After Recovery
        //--------------------------------------

        else if(restore_relays)
        begin

            relay1 <= critical_enable;
            relay2 <= medium_enable;
            relay3 <= low_enable;

            relay_status <= {low_enable, medium_enable, critical_enable};

        end

        //--------------------------------------
        // Normal Operation
        //--------------------------------------

        else
        begin

            relay1 <= critical_enable;
            relay2 <= medium_enable;
            relay3 <= low_enable;

            relay_status <= {low_enable, medium_enable, critical_enable};

        end

    end

end

endmodule
