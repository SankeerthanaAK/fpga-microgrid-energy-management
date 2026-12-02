`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Description:
// Central register bank for the Energy Management Gateway.
// Stores all node information, communication statistics,
// relay status and system status.
//////////////////////////////////////////////////////////////////////////////////

module gateway_registers(

    input               clk,
    input               rst,

    //--------------------------------------------------------
    // Solar Node Inputs
    //--------------------------------------------------------
    input      [15:0]   solar_voltage,
    input      [15:0]   solar_current,
    input      [15:0]   solar_power,

    //--------------------------------------------------------
    // Battery Node Inputs
    //--------------------------------------------------------
    input      [15:0]   battery_voltage,
    input      [15:0]   battery_current,
    input      [15:0]   battery_power,

    //--------------------------------------------------------
    // Load Node Inputs
    //--------------------------------------------------------
    input      [15:0]   load_voltage,
    input      [15:0]   load_current,
    input      [15:0]   load_power,

    //--------------------------------------------------------
    // Node Status
    //--------------------------------------------------------
    input               solar_ok,
    input               battery_ok,
    input               load_ok,

    //--------------------------------------------------------
    // Packet Arrival Indicators
    //--------------------------------------------------------
    input               solar_packet_valid,
    input               battery_packet_valid,
    input               load_packet_valid,

    //--------------------------------------------------------
    // System Status
    //--------------------------------------------------------
    input      [2:0]    relay_state,
    input               fault,
    input               emergency,

    //--------------------------------------------------------
    // Registered Outputs
    //--------------------------------------------------------

    output reg [15:0] solar_voltage_reg,
    output reg [15:0] solar_current_reg,
    output reg [15:0] solar_power_reg,

    output reg [15:0] battery_voltage_reg,
    output reg [15:0] battery_current_reg,
    output reg [15:0] battery_power_reg,

    output reg [15:0] load_voltage_reg,
    output reg [15:0] load_current_reg,
    output reg [15:0] load_power_reg,

    output reg solar_ok_reg,
    output reg battery_ok_reg,
    output reg load_ok_reg,

    //--------------------------------------------------------
    // Packet Counters
    //--------------------------------------------------------

    output reg [7:0] solar_packet_count,
    output reg [7:0] battery_packet_count,
    output reg [7:0] load_packet_count,

    //--------------------------------------------------------
    // System Registers
    //--------------------------------------------------------

    output reg [2:0] relay_state_reg,
    output reg       fault_reg,
    output reg       emergency_reg

);

always @(posedge clk or posedge rst)

begin

    if(rst)

    begin

        //----------------------------------------------------
        // Solar
        //----------------------------------------------------

        solar_voltage_reg <= 16'd0;
        solar_current_reg <= 16'd0;
        solar_power_reg   <= 16'd0;

        //----------------------------------------------------
        // Battery
        //----------------------------------------------------

        battery_voltage_reg <= 16'd0;
        battery_current_reg <= 16'd0;
        battery_power_reg   <= 16'd0;

        //----------------------------------------------------
        // Load
        //----------------------------------------------------

        load_voltage_reg <= 16'd0;
        load_current_reg <= 16'd0;
        load_power_reg   <= 16'd0;

        //----------------------------------------------------
        // Node Status
        //----------------------------------------------------

        solar_ok_reg   <= 1'b0;
        battery_ok_reg <= 1'b0;
        load_ok_reg    <= 1'b0;

        //----------------------------------------------------
        // Packet Counters
        //----------------------------------------------------

        solar_packet_count   <= 8'd0;
        battery_packet_count <= 8'd0;
        load_packet_count    <= 8'd0;

        //----------------------------------------------------
        // System Status
        //----------------------------------------------------

        relay_state_reg <= 3'b000;
        fault_reg       <= 1'b0;
        emergency_reg   <= 1'b0;

    end

    else

    begin

        //----------------------------------------------------
        // Store Solar Information
        //----------------------------------------------------

        solar_voltage_reg <= solar_voltage;
        solar_current_reg <= solar_current;
        solar_power_reg   <= solar_power;

        //----------------------------------------------------
        // Store Battery Information
        //----------------------------------------------------

        battery_voltage_reg <= battery_voltage;
        battery_current_reg <= battery_current;
        battery_power_reg   <= battery_power;

        //----------------------------------------------------
        // Store Load Information
        //----------------------------------------------------

        load_voltage_reg <= load_voltage;
        load_current_reg <= load_current;
        load_power_reg   <= load_power;

        //----------------------------------------------------
        // Store Node Health
        //----------------------------------------------------

        solar_ok_reg   <= solar_ok;
        battery_ok_reg <= battery_ok;
        load_ok_reg    <= load_ok;

        //----------------------------------------------------
        // Count Valid Packets
        //----------------------------------------------------

        if(solar_packet_valid)
            solar_packet_count <= solar_packet_count + 1'b1;

        if(battery_packet_valid)
            battery_packet_count <= battery_packet_count + 1'b1;

        if(load_packet_valid)
            load_packet_count <= load_packet_count + 1'b1;

        //----------------------------------------------------
        // Store System Status
        //----------------------------------------------------

        relay_state_reg <= relay_state;
        fault_reg       <= fault;
        emergency_reg   <= emergency;

    end

end

endmodule
