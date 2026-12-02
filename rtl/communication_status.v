`timescale 1ns / 1ps

//////////////////////////////////////////////////////////////////////////////////
// Module : communication_status
//
// Generates overall communication health information.
//
// Status:
//   000 = Communication healthy
//   001 = CRC error
//   010 = Packet validation error
//   011 = Solar timeout
//   100 = Battery timeout
//   101 = Load timeout
//   110 = General communication failure
//////////////////////////////////////////////////////////////////////////////////

module communication_status(

    input clk,
    input rst,

    //--------------------------------------------------------
    // Packet information
    //--------------------------------------------------------

    input packet_received,
    input packet_valid,

    //--------------------------------------------------------
    // Error information
    //--------------------------------------------------------

    input crc_error,
    input validation_error,

    //--------------------------------------------------------
    // Timeout information
    //--------------------------------------------------------

    input solar_timeout,
    input battery_timeout,
    input load_timeout,

    input communication_timeout,

    //--------------------------------------------------------
    // Outputs
    //--------------------------------------------------------

    output reg communication_ok,
    output reg communication_fault,

    output reg [2:0] status_code,

    output reg [15:0] valid_packet_count,
    output reg [15:0] error_count

);

    //--------------------------------------------------------
    // Status codes
    //--------------------------------------------------------

    localparam STATUS_OK       = 3'b000;
    localparam CRC_ERROR       = 3'b001;
    localparam VALIDATION_ERR  = 3'b010;
    localparam SOLAR_TIMEOUT   = 3'b011;
    localparam BATTERY_TIMEOUT = 3'b100;
    localparam LOAD_TIMEOUT    = 3'b101;
    localparam COMM_FAILURE    = 3'b110;

    //--------------------------------------------------------
    // Status logic
    //--------------------------------------------------------

    always @(posedge clk or posedge rst)
    begin

        if (rst)
        begin

            communication_ok    <= 1'b0;
            communication_fault <= 1'b0;

            status_code         <= STATUS_OK;

            valid_packet_count  <= 16'd0;
            error_count         <= 16'd0;

        end

        else
        begin

            //------------------------------------------------
            // Packet counters
            //------------------------------------------------

            if (packet_valid)
                valid_packet_count <= valid_packet_count + 1'b1;

            if (crc_error ||
                validation_error ||
                communication_timeout)
            begin

                error_count <= error_count + 1'b1;

            end


            //------------------------------------------------
            // Default status
            //------------------------------------------------

            communication_ok    <= 1'b1;
            communication_fault <= 1'b0;

            status_code <= STATUS_OK;


            //------------------------------------------------
            // Priority of communication faults
            //------------------------------------------------

            if (communication_timeout)
            begin

                communication_ok    <= 1'b0;
                communication_fault <= 1'b1;
                status_code         <= COMM_FAILURE;

            end

            else if (solar_timeout)
            begin

                communication_ok    <= 1'b0;
                communication_fault <= 1'b1;
                status_code         <= SOLAR_TIMEOUT;

            end

            else if (battery_timeout)
            begin

                communication_ok    <= 1'b0;
                communication_fault <= 1'b1;
                status_code         <= BATTERY_TIMEOUT;

            end

            else if (load_timeout)
            begin

                communication_ok    <= 1'b0;
                communication_fault <= 1'b1;
                status_code         <= LOAD_TIMEOUT;

            end

            else if (crc_error)
            begin

                communication_ok    <= 1'b0;
                communication_fault <= 1'b1;
                status_code         <= CRC_ERROR;

            end

            else if (validation_error)
            begin

                communication_ok    <= 1'b0;
                communication_fault <= 1'b1;
                status_code         <= VALIDATION_ERR;

            end

        end

    end

endmodule
