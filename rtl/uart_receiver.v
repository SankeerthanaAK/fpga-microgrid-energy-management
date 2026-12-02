`timescale 1ns / 1ps

module uart_receiver
#(
    parameter CLK_FREQ  = 125000000,
    parameter BAUD_RATE = 115200
)
(
    input  wire clk,
    input  wire rst,

    input  wire uart_rx,

    output reg  [7:0] rx_byte,
    output reg        rx_valid,
    output reg        frame_error,
    output wire [2:0] debug_state
);

localparam integer BAUD_DIV  = CLK_FREQ / BAUD_RATE;
localparam integer HALF_BAUD = BAUD_DIV/2;

localparam IDLE  = 3'd0;
localparam START = 3'd1;
localparam DATA  = 3'd2;
localparam STOP  = 3'd3;

reg [2:0] state = IDLE;

assign debug_state = state;

//--------------------------------------------------
// Synchronizer
//--------------------------------------------------

reg rx_sync0 = 1'b1;
reg rx_sync1 = 1'b1;

always @(posedge clk)
begin
    rx_sync0 <= uart_rx;
    rx_sync1 <= rx_sync0;
end

//--------------------------------------------------

reg [15:0] baud_counter = 0;
reg [2:0] bit_counter = 0;

reg [7:0] shift_reg = 0;

always @(posedge clk)
begin

    if(rst)
    begin

        state <= IDLE;

        baud_counter <= 0;
        bit_counter <= 0;

        shift_reg <= 0;

        rx_byte <= 0;
        rx_valid <= 0;
        frame_error <= 0;

    end

    else
    begin

        rx_valid <= 0;
        frame_error <= 0;

        case(state)

        //------------------------------------------
        // Wait for falling edge
        //------------------------------------------

        IDLE:
        begin

            baud_counter <= 0;
            bit_counter <= 0;

            if(rx_sync1 == 0)
                state <= START;

        end

        //------------------------------------------
        // Verify middle of start bit
        //------------------------------------------

        START:
        begin

            if(baud_counter == HALF_BAUD)
            begin

                baud_counter <= 0;

                if(rx_sync1 == 0)
                    state <= DATA;
                else
                    state <= IDLE;

            end

            else

                baud_counter <= baud_counter + 1;

        end

        //------------------------------------------
        // Receive 8 bits
        //------------------------------------------

        DATA:
        begin

            if(baud_counter == BAUD_DIV-1)
            begin

                baud_counter <= 0;

                shift_reg[bit_counter] <= rx_sync1;

                if(bit_counter == 3'd7)
                begin
                    bit_counter <= 0;
                    state <= STOP;
                end
                else
                    bit_counter <= bit_counter + 1;

            end

            else

                baud_counter <= baud_counter + 1;

        end

        //------------------------------------------
        // Stop bit
        //------------------------------------------

        STOP:
        begin

            if(baud_counter == BAUD_DIV-1)
            begin

                baud_counter <= 0;

                if(rx_sync1)
                begin
                    rx_byte <= shift_reg;
                    rx_valid <= 1'b1;
                end
                else
                begin
                    frame_error <= 1'b1;
                end

                state <= IDLE;

            end

            else

                baud_counter <= baud_counter + 1;

        end

        default:
            state <= IDLE;

        endcase

    end

end

endmodule