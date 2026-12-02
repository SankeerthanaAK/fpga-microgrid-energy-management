`timescale 1ns / 1ps

//////////////////////////////////////////////////////////////////////////////////
// Module : packet_validator
//
// Validates a decoded packet.
//
// Checks:
// 1. Packet received
// 2. CRC valid
// 3. Valid node ID
// 4. Valid status
//////////////////////////////////////////////////////////////////////////////////

module packet_validator #(
    // FIX: node ID this UART port must carry (01 solar, 02 battery, 03 load).
    // 8'h00 = accept any valid ID (old behaviour).
    parameter [7:0] EXPECTED_NODE = 8'h00
)(

    input clk,
    input rst,

    input packet_received,

    input [7:0] node_id,
    input [7:0] status,

    input crc_valid,
    input crc_error,

    output reg packet_valid,
    output reg validation_error,

    output reg node_valid,
    output reg status_valid

);

    //--------------------------------------------------------
    // Node IDs
    //--------------------------------------------------------

    localparam SOLAR_NODE   = 8'h01;
    localparam BATTERY_NODE = 8'h02;
    localparam LOAD_NODE    = 8'h03;

    // FIX: known ID AND (if configured) the ID expected on this port.
    // A packet with the wrong ID raises validation_error and is not stored,
    // so this port's watchdog times out -> a wiring mix-up shows as a fault.
    wire id_known = (node_id == SOLAR_NODE) || (node_id == BATTERY_NODE) || (node_id == LOAD_NODE);
    wire id_ok    = id_known && ((EXPECTED_NODE == 8'h00) || (node_id == EXPECTED_NODE));

    //--------------------------------------------------------
    // Validation
    //--------------------------------------------------------

    always @(posedge clk or posedge rst)
    begin

        if (rst)
        begin
            packet_valid     <= 1'b0;
            validation_error <= 1'b0;

            node_valid       <= 1'b0;
            status_valid     <= 1'b0;
        end

        else
        begin

            packet_valid     <= 1'b0;
            validation_error <= 1'b0;

            node_valid       <= 1'b0;
            status_valid     <= 1'b0;

            if(crc_valid)
            begin

                //------------------------------------------------
                // Node ID validation
                //------------------------------------------------

                if (id_ok)
                begin
                    node_valid <= 1'b1;
                end

                //------------------------------------------------
                // Status validation
                //------------------------------------------------

                if (status == 8'h01)
                    status_valid <= 1'b1;

                //------------------------------------------------
                // Final packet validation
                //------------------------------------------------

                if (crc_valid &&
                    !crc_error &&
                    id_ok &&
                    (status == 8'h01))
                begin

                    packet_valid <= 1'b1;

                end

                else
                begin

                    validation_error <= 1'b1;

                end

            end

        end

    end

endmodule
