`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Project : Distributed Renewable Energy Management System
// Module  : over_current
//
// Description:
// Detects over-current and short circuit on the load with a per-PACKET filter.
//   warning       : latest reading >= WARNING_LEVEL
//   over_current  : FILTER_COUNT consecutive readings >= OVERCURRENT_LEVEL
//   short_circuit : ONE reading >= SHORT_LEVEL (no delay: a short must trip at once)
//                   (also sets over_current)
//   recovered     : one-clock pulse when a reading drops below WARNING_LEVEL
//
// FIX: the old filter counted CLOCK cycles (40 ns), i.e. no filtering at all.
// Readings are now evaluated only on 'sample' (one pulse per new load packet).
//////////////////////////////////////////////////////////////////////////////////

module over_current #(
    parameter [15:0] WARNING_LEVEL     = 16'd10,
    parameter [15:0] OVERCURRENT_LEVEL = 16'd15,
    parameter [15:0] SHORT_LEVEL       = 16'd20,
    parameter integer FILTER_COUNT     = 2        // consecutive packets for over-current
)(
    input clk,
    input rst,

    input        sample,        // 1-clock pulse: a new reading is in 'current'
    input [15:0] current,

    output reg warning,
    output reg over_current,
    output reg short_circuit,
    output reg recovered
);

reg [3:0] counter;

// Load current is sent signed (x1000). A negative reading (INA219 reverse) is
// treated as 0 A so it can never look like a huge over-current.
wire [15:0] i_pos = current[15] ? 16'd0 : current;

always @(posedge clk or posedge rst)
begin
    if (rst) begin
        warning       <= 1'b0;
        over_current  <= 1'b0;
        short_circuit <= 1'b0;
        recovered     <= 1'b0;
        counter       <= 4'd0;
    end else begin
        recovered <= 1'b0;

        if (sample) begin
            warning <= (i_pos >= WARNING_LEVEL);

            if (i_pos >= SHORT_LEVEL) begin
                short_circuit <= 1'b1;              // immediate
                over_current  <= 1'b1;
                if (counter < FILTER_COUNT) counter <= counter + 1'b1;
            end else if (i_pos >= OVERCURRENT_LEVEL) begin
                short_circuit <= 1'b0;
                if (counter < FILTER_COUNT) counter <= counter + 1'b1;
                if (counter + 1 >= FILTER_COUNT) over_current <= 1'b1;
            end else begin
                counter       <= 4'd0;
                over_current  <= 1'b0;
                short_circuit <= 1'b0;
                if (i_pos < WARNING_LEVEL && (warning || over_current))
                    recovered <= 1'b1;
            end
        end
    end
end

endmodule
