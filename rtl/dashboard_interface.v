`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Project : Distributed Renewable Energy Management System
// Module  : dashboard_interface
//
// Builds an 18-byte FPGA status frame after every stored node packet and
// hands it byte-by-byte to uart_transmitter (handshake on tx_busy).
//
// Frame (multi-byte fields big-endian, same scaling as the ESP32 packets):
//   0      0xA5  start
//   1      node ID of the packet that triggered this frame (01/02/03)
//   2-3    voltage  (V x100)
//   4-5    current  (A x1000, signed)
//   6-7    power    (W x100, signed)
//   8-9    battery stored energy (Wh x100)
//   10     fault code (fault_priority, low 4 bits)
//   11     flags : [7] relay3 on [6] relay2 on [5] relay1 on [4] emergency
//                  [3] hard trip [2] node fault [1] startup done [0] E-stop latched
//   12     health: [7] system [6] load [5] battery [4] solar
//                  [2] load online [1] battery online [0] solar online
//   13-15  packets received: solar, battery, load (8-bit, wrap)
//   16     XOR of bytes 1..15
//   17     0x5A  end
//
// FIX: the original module streamed one byte PER CLOCK with no handshake (no
// UART could keep up), sent only the low byte of 16-bit values, computed the
// checksum from stale registers, and its output was not connected anywhere.
//////////////////////////////////////////////////////////////////////////////////

module dashboard_interface(
    input clk,
    input rst,

    input        packet_send,       // 1-clock pulse: snapshot fields and send
    input [7:0]  node_id,
    input [15:0] voltage,
    input [15:0] current,
    input [15:0] power,
    input [15:0] battery_energy,
    input [3:0]  fault_code,
    input [7:0]  flags,
    input [7:0]  health,
    input [7:0]  solar_count,
    input [7:0]  battery_count,
    input [7:0]  load_count,

    input        tx_busy,           // from uart_transmitter

    output reg [7:0] uart_data,
    output reg       uart_valid,    // 1-clock tx_start pulse
    output reg       packet_ready   // 1 while a frame is being sent
);

localparam [4:0] LAST = 5'd17;

reg [7:0] frame [0:17];
reg [4:0] index;
reg [7:0] checksum;
reg [1:0] state;

localparam IDLE      = 2'd0,
           SEND      = 2'd1,
           WAIT_HIGH = 2'd2,
           WAIT_LOW  = 2'd3;

integer k;

always @(posedge clk or posedge rst)
begin
    if (rst) begin
        uart_data    <= 8'd0;
        uart_valid   <= 1'b0;
        packet_ready <= 1'b0;
        index        <= 5'd0;
        checksum     <= 8'd0;
        state        <= IDLE;
        for (k = 0; k < 18; k = k + 1) frame[k] <= 8'd0;
    end else begin
        uart_valid <= 1'b0;

        case (state)
        IDLE:
            if (packet_send) begin              // snapshot (new requests while busy are skipped)
                frame[0]  <= 8'hA5;
                frame[1]  <= node_id;
                frame[2]  <= voltage[15:8];        frame[3]  <= voltage[7:0];
                frame[4]  <= current[15:8];        frame[5]  <= current[7:0];
                frame[6]  <= power[15:8];          frame[7]  <= power[7:0];
                frame[8]  <= battery_energy[15:8]; frame[9]  <= battery_energy[7:0];
                frame[10] <= {4'd0, fault_code};
                frame[11] <= flags;
                frame[12] <= health;
                frame[13] <= solar_count;
                frame[14] <= battery_count;
                frame[15] <= load_count;
                frame[17] <= 8'h5A;
                index        <= 5'd0;
                checksum     <= 8'd0;
                packet_ready <= 1'b1;
                state        <= SEND;
            end

        SEND:
            if (!tx_busy) begin
                uart_data  <= (index == 5'd16) ? checksum : frame[index];
                uart_valid <= 1'b1;
                if (index >= 5'd1 && index <= 5'd15)
                    checksum <= checksum ^ frame[index];
                state <= WAIT_HIGH;
            end

        WAIT_HIGH:                              // transmitter has accepted the byte
            if (tx_busy) state <= WAIT_LOW;

        WAIT_LOW:                               // byte finished
            if (!tx_busy) begin
                if (index == LAST) begin
                    packet_ready <= 1'b0;
                    state        <= IDLE;
                end else begin
                    index <= index + 1'b1;
                    state <= SEND;
                end
            end
        endcase
    end
end

endmodule
