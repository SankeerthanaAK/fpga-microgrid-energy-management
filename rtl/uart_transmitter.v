`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Project : Distributed Renewable Energy Management System
// Module  : uart_transmitter
//
// 8N1 UART transmitter (115200 baud at 125 MHz by default).
// Pulse tx_start for one clock with tx_data valid while tx_busy = 0.
// tx_busy goes high on the next clock and stays high until the stop bit ends.
//////////////////////////////////////////////////////////////////////////////////

module uart_transmitter #(
    parameter CLK_FREQ  = 125000000,
    parameter BAUD_RATE = 115200
)(
    input  wire       clk,
    input  wire       rst,
    input  wire       tx_start,
    input  wire [7:0] tx_data,
    output reg        tx,
    output reg        tx_busy
);

localparam integer BAUD_DIV = CLK_FREQ / BAUD_RATE;   // 1085

reg [15:0] baud_counter;
reg [3:0]  bit_index;      // 0 = start, 1..8 = data, 9 = stop
reg [9:0]  frame;          // {stop, data[7:0], start}

always @(posedge clk or posedge rst)
begin
    if (rst) begin
        tx           <= 1'b1;     // idle high
        tx_busy      <= 1'b0;
        baud_counter <= 16'd0;
        bit_index    <= 4'd0;
        frame        <= 10'h3FF;
    end else if (!tx_busy) begin
        tx <= 1'b1;
        if (tx_start) begin
            frame        <= {1'b1, tx_data, 1'b0};
            tx_busy      <= 1'b1;
            baud_counter <= 16'd0;
            bit_index    <= 4'd0;
            tx           <= 1'b0;                 // start bit
        end
    end else begin
        if (baud_counter == BAUD_DIV - 1) begin
            baud_counter <= 16'd0;
            if (bit_index == 4'd9) begin
                tx_busy <= 1'b0;                  // stop bit finished
                tx      <= 1'b1;
            end else begin
                bit_index <= bit_index + 1'b1;
                tx        <= frame[bit_index + 1];
            end
        end else begin
            baud_counter <= baud_counter + 1'b1;
        end
    end
end

endmodule
