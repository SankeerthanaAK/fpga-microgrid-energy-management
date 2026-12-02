`timescale 1ns / 1ps

//////////////////////////////////////////////////////////////////////////////////
// Module : timeout_manager
//
// Detects communication timeout for Solar, Battery and Load nodes.
//
// A node is considered timed out if no valid packet is received
// within TIMEOUT_LIMIT clock cycles.
//////////////////////////////////////////////////////////////////////////////////

module timeout_manager(

    input clk,
    input rst,

    input [7:0] current_node,

    input packet_valid,
    input [7:0] received_node_id,

    output reg solar_timeout,
    output reg battery_timeout,
    output reg load_timeout,

    output reg communication_timeout

);

    //--------------------------------------------------------
    // Node IDs
    //--------------------------------------------------------

    localparam SOLAR_NODE   = 8'h01;
    localparam BATTERY_NODE = 8'h02;
    localparam LOAD_NODE    = 8'h03;

    //--------------------------------------------------------
    // Timeout value
    //
    // For simulation this can be made small.
    // For hardware, calculate according to desired timeout.
    //--------------------------------------------------------

    // FIX: was 1_000_000 cycles = 8 ms at 125 MHz, but the ESP32 sends
    // once per second, so every node timed out between packets.
    // 3 s = 3 missed packets.
    parameter TIMEOUT_LIMIT = 32'd375_000_000;

    // FIX: only supervise nodes that are physically installed.
    // bit0 = solar, bit1 = battery, bit2 = load.
    // NOTE: overridden from distributed_microgrid_top (parameter NODE_MASK).
    // Change it THERE, not here.
    parameter [2:0] NODE_MASK = 3'b111;

    reg [31:0] solar_counter;
    reg [31:0] battery_counter;
    reg [31:0] load_counter;

    // FIX: each node has its own UART and transmits on its own schedule,
    // so every watchdog runs all the time instead of only while the
    // round-robin scheduler is "pointing" at that node.
    // current_node is kept as a port but is no longer used here.
    always @(posedge clk or posedge rst)
    begin
        if (rst)
        begin
            solar_counter   <= 0;
            battery_counter <= 0;
            load_counter    <= 0;
            solar_timeout   <= 0;
            battery_timeout <= 0;
            load_timeout    <= 0;
            communication_timeout <= 0;
        end
        else
        begin
            if (packet_valid && received_node_id == SOLAR_NODE) begin
                solar_counter <= 0;  solar_timeout <= 0;
            end else if (solar_counter < TIMEOUT_LIMIT)
                solar_counter <= solar_counter + 1'b1;
            else
                solar_timeout <= NODE_MASK[0];

            if (packet_valid && received_node_id == BATTERY_NODE) begin
                battery_counter <= 0;  battery_timeout <= 0;
            end else if (battery_counter < TIMEOUT_LIMIT)
                battery_counter <= battery_counter + 1'b1;
            else
                battery_timeout <= NODE_MASK[1];

            if (packet_valid && received_node_id == LOAD_NODE) begin
                load_counter <= 0;  load_timeout <= 0;
            end else if (load_counter < TIMEOUT_LIMIT)
                load_counter <= load_counter + 1'b1;
            else
                load_timeout <= NODE_MASK[2];

            // Level signal: high while any supervised node is silent.
            communication_timeout <= solar_timeout | battery_timeout | load_timeout;
        end
    end

endmodule
