`timescale 1ns / 1ps

//////////////////////////////////////////////////////////////////////////////////
// Module : crc16_checker
//
// CRC-16-CCITT
// Polynomial : 0x1021
// Initial    : 0xFFFF
//
// CRC calculated over:
// Node ID + Voltage + Current + Power + Energy + Status
//////////////////////////////////////////////////////////////////////////////////

module crc16_checker(

    input clk,
    input rst,

    input        packet_received,

    input [7:0]  node_id,
    input [15:0] voltage,
    input [15:0] current,
    input [15:0] power,
    input [15:0] energy,
    input [7:0]  status,

    input [15:0] received_crc,

    output reg [15:0] calculated_crc,
    output reg        crc_valid,
    output reg        crc_error

);

    //--------------------------------------------------------
    // CRC function
    //--------------------------------------------------------

    function [15:0] crc8_update;

        input [15:0] crc;
        input [7:0]  data;

        integer i;
        reg [15:0] c;

        begin

            c = crc ^ (data << 8);

            for (i = 0; i < 8; i = i + 1)
            begin

                if (c[15])
                    c = (c << 1) ^ 16'h1021;
                else
                    c = c << 1;

            end

            crc8_update = c;

        end

    endfunction


    //--------------------------------------------------------
    // CRC calculation
    //--------------------------------------------------------

    reg [15:0] crc_temp;

    always @(*)
    begin

        crc_temp = 16'hFFFF;

        crc_temp = crc8_update(crc_temp, node_id);

        crc_temp = crc8_update(crc_temp, voltage[15:8]);
        crc_temp = crc8_update(crc_temp, voltage[7:0]);

        crc_temp = crc8_update(crc_temp, current[15:8]);
        crc_temp = crc8_update(crc_temp, current[7:0]);

        crc_temp = crc8_update(crc_temp, power[15:8]);
        crc_temp = crc8_update(crc_temp, power[7:0]);

        crc_temp = crc8_update(crc_temp, energy[15:8]);
        crc_temp = crc8_update(crc_temp, energy[7:0]);

        crc_temp = crc8_update(crc_temp, status);

    end


    //--------------------------------------------------------
    // Compare CRC
    //--------------------------------------------------------

    always @(posedge clk or posedge rst)
    begin

        if (rst)
        begin
            calculated_crc <= 16'hFFFF;
            crc_valid      <= 1'b0;
            crc_error      <= 1'b0;
        end

        else
        begin

            crc_valid <= 1'b0;
            crc_error <= 1'b0;

            if (packet_received)
            begin

                calculated_crc <= crc_temp;

                if (crc_temp == received_crc)
                    crc_valid <= 1'b1;
                else
                    crc_error <= 1'b1;

            end

        end

    end

endmodule
