`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Project : Distributed Renewable Energy Management System
// Module  : over_voltage
//
// Description:
// Detects over-voltage on the load bus with a per-PACKET filter.
//   warning          : latest reading >= WARNING_LEVEL
//   over_voltage /
//   critical_voltage : FILTER_COUNT consecutive readings >= CRITICAL_LEVEL
//   recovered        : one-clock pulse when a reading drops below WARNING_LEVEL
//
// FIX: the old filter counted CLOCK cycles (5 x 8 ns = 40 ns). The input only
// changes once per packet, so it filtered nothing and a single noisy reading
// tripped every relay. Readings are now evaluated only on 'sample' (one pulse
// per new load packet) and FILTER_COUNT packets in a row are required.
//////////////////////////////////////////////////////////////////////////////////

module over_voltage #(
    parameter [15:0] WARNING_LEVEL  = 16'd240,
    parameter [15:0] CRITICAL_LEVEL = 16'd260,
    parameter integer FILTER_COUNT  = 2          // consecutive bad packets to trip
)(
    input clk,
    input rst,

    input        sample,        // 1-clock pulse: a new reading is in 'voltage'
    input [15:0] voltage,

    output reg warning,
    output reg over_voltage,
    output reg critical_voltage,
    output reg recovered
);

reg [3:0] counter;

always @(posedge clk or posedge rst)
begin
    if (rst) begin
        warning          <= 1'b0;
        over_voltage     <= 1'b0;
        critical_voltage <= 1'b0;
        recovered        <= 1'b0;
        counter          <= 4'd0;
    end else begin
        recovered <= 1'b0;

        if (sample) begin
            warning <= (voltage >= WARNING_LEVEL);

            if (voltage >= CRITICAL_LEVEL) begin
                if (counter < FILTER_COUNT) counter <= counter + 1'b1;
                if (counter + 1 >= FILTER_COUNT) begin
                    over_voltage     <= 1'b1;
                    critical_voltage <= 1'b1;
                end
            end else begin
                counter          <= 4'd0;
                over_voltage     <= 1'b0;
                critical_voltage <= 1'b0;
                if (voltage < WARNING_LEVEL && (warning || over_voltage))
                    recovered <= 1'b1;
            end
        end
    end
end

endmodule
