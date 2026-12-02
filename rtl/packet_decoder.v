`timescale 1ns / 1ps

//////////////////////////////////////////////////////////////////////////////////
// Project : Distributed Renewable Energy Management System
// Module  : packet_decoder
//
// Description:
// Receives UART bytes and reconstructs the fixed-length microgrid packet.
//
// Packet:
//   Byte 0      : Start = AA
//   Byte 1      : Node ID
//   Byte 2-3    : Voltage
//   Byte 4-5    : Current
//   Byte 6-7    : Power
//   Byte 8-9    : Energy
//   Byte 10     : Status
//   Byte 11-12  : CRC
//////////////////////////////////////////////////////////////////////////////////

module packet_decoder #(
    // FIX: inter-byte timeout. Bytes of one packet arrive ~87 us apart; if
    // more than this many clocks pass mid-packet (default 2 ms at 125 MHz),
    // the partial packet is dropped and the decoder waits for a new 0xAA.
    // Without it, one lost byte made the decoder swallow the start of the
    // next packet as data.
    parameter integer INTERBYTE_TIMEOUT = 250_000
)(

    input clk,
    input rst,

    // UART byte interface
    input       [7:0] rx_byte,
    input             rx_valid,

    // Decoded packet
    output reg        packet_received,

    output reg [7:0]  node_id,
    output reg [15:0] voltage,
    output reg [15:0] current,
    output reg [15:0] power,
    output reg [15:0] energy,
    output reg [7:0]  status,

    output reg [15:0] received_crc,
    output [3:0] debug_count,
    output [3:0] debug_state

);

    //--------------------------------------------------------
    // Constants
    //--------------------------------------------------------

    localparam START_BYTE = 8'hAA;

    //--------------------------------------------------------
    // States
    //--------------------------------------------------------

    localparam WAIT_START = 4'd0;
    localparam RECEIVE    = 4'd1;
    localparam COMPLETE   = 4'd2;

    reg [3:0] state;
    reg [17:0] idle_count;
    reg [3:0] byte_count;

    assign debug_count = byte_count;
    assign debug_state = state;

    //--------------------------------------------------------
    // Decoder
    //--------------------------------------------------------

    always @(posedge clk or posedge rst)
    begin

        if(rst)
        begin
            state <= WAIT_START;
            byte_count <= 0;

            node_id <= 0;
            voltage <= 0;
            current <= 0;
            power <= 0;
            energy <= 0;
            status <= 0;

            received_crc <= 0;
            packet_received <= 0;
            idle_count <= 0;
        end

        else
        begin

            // One-clock pulse
            packet_received <= 1'b0;

            case(state)

            //------------------------------------------------
            // WAIT FOR START BYTE
            //------------------------------------------------

            WAIT_START:
            begin

                if(rx_valid && rx_byte == START_BYTE)
                begin
                    byte_count <= 0;
                    idle_count <= 0;
                    state <= RECEIVE;
                end

            end

            //------------------------------------------------
            // RECEIVE PACKET
            //------------------------------------------------

            RECEIVE:
            begin
                // FIX: inter-byte timeout
                if(rx_valid)
                    idle_count <= 0;
                else if(idle_count >= INTERBYTE_TIMEOUT)
                begin
                    idle_count <= 0;
                    byte_count <= 0;
                    state      <= WAIT_START;
                end
                else
                    idle_count <= idle_count + 1'b1;


                if(rx_valid)
                begin

                    case(byte_count)

                        // Node ID
                        4'd0:
                            node_id <= rx_byte;

                        // Voltage
                        4'd1:
                            voltage[15:8] <= rx_byte;

                        4'd2:
                            voltage[7:0] <= rx_byte;

                        // Current
                        4'd3:
                            current[15:8] <= rx_byte;

                        4'd4:
                            current[7:0] <= rx_byte;

                        // Power
                        4'd5:
                            power[15:8] <= rx_byte;

                        4'd6:
                            power[7:0] <= rx_byte;

                        // Energy
                        4'd7:
                            energy[15:8] <= rx_byte;

                        4'd8:
                            energy[7:0] <= rx_byte;

                        // Status
                        4'd9:
                            status <= rx_byte;

                        // CRC MSB
                        4'd10:
                            received_crc[15:8] <= rx_byte;

                        // CRC LSB
                        4'd11:
                        begin
                            received_crc[7:0] <= rx_byte;
                            state <= COMPLETE;
                        end

                    endcase

                    if(byte_count < 11)
                        byte_count <= byte_count + 1'b1;

                end

            end

            //------------------------------------------------
            // PACKET COMPLETE
            //------------------------------------------------

            COMPLETE:
            begin

                packet_received <= 1'b1;

                state <= WAIT_START;
                byte_count <= 0;

            end

            //------------------------------------------------

            default:
            begin
                state <= WAIT_START;
                byte_count <= 0;
            end

            endcase

        end

    end

endmodule
