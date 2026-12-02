`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Project : Distributed Renewable Energy Management System
// Module  : distributed_microgrid_top
//
// Description:
// Top-level module integrating all FPGA subsystems.
//
// Subsystems:
// • Gateway
// • Communication
// • Monitoring
// • Energy Management
// • Protection
// • Interface
//////////////////////////////////////////////////////////////////////////////////

module distributed_microgrid_top #(
    // Which nodes are installed and supervised: bit0 = solar, bit1 = battery, bit2 = load.
    // Used by BOTH the watchdog (timeout_manager) and the start-up gate below.
    parameter [2:0] NODE_MASK = 3'b111
)(

input clk,
input rst,

//--------------------------------------------------
// UART Interface
//--------------------------------------------------

// Solar ESP32
input solar_uart_rx,
output solar_uart_tx,

// Battery ESP32
input battery_uart_rx,
output battery_uart_tx,

// Load ESP32
input load_uart_rx,
output load_uart_tx,

//--------------------------------------------------
// Sensor Inputs
//--------------------------------------------------

//--------------------------------------------------
// Manual Control
//--------------------------------------------------

input manual_reset,
input manual_emergency,

//--------------------------------------------------
// Outputs
//--------------------------------------------------

output relay1,
output relay2,
output relay3,

output buzzer,

output led_green,
output led_yellow,
output led_red,
output led_blue

);

//--------------------------------------------------
// Gateway
//--------------------------------------------------

wire gateway_enable;
wire [3:0] gateway_state;

//--------------------------------------------------
// Communication
//--------------------------------------------------

wire packet_valid;
wire crc_valid;

wire [7:0] node_id;

wire [15:0] voltage_data;
wire [15:0] current_data;
wire [15:0] power_data;
wire [15:0] energy_data;

//--------------------------------------------------
// Monitoring
//--------------------------------------------------

wire node_online;
wire node_fault;

wire communication_ok;

wire [31:0] total_energy;

//--------------------------------------------------
// Load Scheduler
//--------------------------------------------------

wire critical_load;
wire medium_load;
wire low_load;

wire [2:0] scheduled_loads;
wire schedule_complete;

//--------------------------------------------------
// Power Calculator Outputs
//--------------------------------------------------

wire [31:0] solar_power_calc;
wire [31:0] battery_power_calc;
wire [31:0] load_power_calc;

wire [31:0] total_input_power;

wire [15:0] solar_error;
wire [15:0] battery_error;
wire [15:0] load_error;

wire solar_valid;
wire battery_valid;
wire load_valid;

wire power_deficit;
wire power_imbalance;

wire [7:0] efficiency;

//--------------------------------------------------
// Communication Status
//--------------------------------------------------

wire communication_fault;

wire [2:0] status_code;

wire [15:0] valid_packet_count;
wire [15:0] error_count;
wire solar_communication_ok;
wire solar_communication_fault;

wire [2:0] solar_status_code;

wire [15:0] solar_valid_packet_count;
wire [15:0] solar_error_count;

wire battery_communication_ok;
wire battery_communication_fault;

wire [2:0] battery_status_code;

wire [15:0] battery_valid_packet_count;
wire [15:0] battery_error_count;

wire load_communication_ok;
wire load_communication_fault;

wire [2:0] load_status_code;

wire [15:0] load_valid_packet_count;
wire [15:0] load_error_count;

//--------------------------------------------------
// Energy Management
//--------------------------------------------------

wire [15:0] total_generation;
wire [15:0] power_margin;

wire deficit;

wire critical_enable;
wire medium_enable;
wire low_enable;

wire emergency_active;

wire [3:0] fault_code;
//--------------------------------------------------
// Protection
//--------------------------------------------------

wire warning_voltage;
wire critical_voltage;

wire warning_current;
wire over_current;

wire short_circuit;

wire communication_failure;

wire trip_relay;

wire dashboard_alarm;

wire system_fault;

wire recovery_enable;

wire restore_relays;

//--------------------------------------------------
// Interface
//--------------------------------------------------

wire [2:0] relay_status;

wire packet_ready;

wire uart_valid;
wire [7:0] uart_data;

//--------------------------------------------------
// Communication Signals
//--------------------------------------------------

wire [7:0] start_byte;
wire [7:0] end_byte;
wire [15:0] voltage;
wire [15:0] current;
wire [15:0] power;
wire [15:0] energy;
wire [7:0] battery_level;
wire [15:0] instant_power;
wire [15:0] solar_power;
wire [15:0] battery_power;
wire [15:0] load_power;
wire [1:0] fault_level;
wire allow_recovery;
wire node_recovered;
wire [2:0] relay_command;
wire [15:0] stored_voltage;
wire [15:0] stored_current;
wire [15:0] stored_power;
wire [15:0] stored_energy;
wire [7:0] received_crc;
// FSM -> Controller
wire receive_en;
wire validate_en;
wire database_en;
wire energy_en;
wire protection_en;
wire load_en;
wire relay_en;

// Controller -> Modules
wire packet_decoder_start;
wire packet_validator_start;
wire register_update;
wire energy_calculate;
wire protection_check;
wire load_calculate;
wire relay_update;

//--------------------------------------------------
// Gateway FSM Signals
//--------------------------------------------------
wire idle_flag;
// Registered Outputs
wire [15:0] solar_voltage_reg;
wire [15:0] solar_current_reg;
wire [15:0] solar_power_reg;

wire [15:0] battery_voltage_reg;
wire [15:0] battery_current_reg;
wire [15:0] battery_power_reg;

wire [15:0] load_voltage_reg;
wire [15:0] load_current_reg;
wire [15:0] load_power_reg;

wire solar_ok_reg;
wire battery_ok_reg;
wire load_ok_reg;

wire [7:0] solar_packet_count;
wire [7:0] battery_packet_count;
wire [7:0] load_packet_count;

wire [2:0] relay_state_reg;
wire fault_reg;
wire emergency_reg;
//--------------------------------------------------
// Gateway Registers Input Signals
//--------------------------------------------------

wire solar_ok;
wire battery_ok;
wire load_ok;

wire solar_packet_valid;
wire battery_packet_valid;
wire load_packet_valid;

wire [2:0] relay_state;

wire fault;
wire emergency;

wire [7:0] rx_byte;
wire       rx_valid;

wire [7:0] status;

wire [15:0] calculated_crc;
wire crc_error;

wire validation_error;
wire node_valid;
wire status_valid;

//--------------------------------------------------
// Node Scheduler Signals
//--------------------------------------------------

wire [7:0] current_node;
wire request_node;
wire cycle_complete;

//--------------------------------------------------
// Timeout Manager Signals
//--------------------------------------------------

wire solar_timeout;
wire battery_timeout;
wire load_timeout;

wire communication_timeout;

// Timestamp
wire [15:0] timestamp;

// Solar
wire [15:0] solar_voltage_prev;
wire [15:0] solar_current_prev;
wire [15:0] solar_power_prev;
wire [7:0]  solar_status;
wire [15:0] solar_timestamp;
wire solar_data_valid;
wire [15:0] solar_updates;

// Battery
wire [15:0] battery_voltage_prev;
wire [15:0] battery_current_prev;
wire [15:0] battery_power_prev;
wire [7:0]  battery_status;
wire [15:0] battery_timestamp;
wire battery_data_valid;
wire [15:0] battery_updates;

// Load
wire [15:0] load_voltage_prev;
wire [15:0] load_current_prev;
wire [15:0] load_power_prev;
wire [7:0]  load_status;
wire [15:0] load_timestamp;
wire load_data_valid;
wire [15:0] load_updates;

//------------------------------------------------
// Node Health Monitor Signals
//------------------------------------------------

wire solar_health;
wire battery_health;
wire load_health;

wire system_health;

wire [15:0] fault_counter;

//------------------------------------------------------------
// Energy Monitor Signals
//------------------------------------------------------------

wire [47:0] solar_energy;
wire [47:0] battery_energy;
wire [47:0] load_energy;

wire [47:0] total_generated_energy;
wire [47:0] total_consumed_energy;

wire [47:0] net_energy;

wire [7:0] renewable_percentage;
wire [7:0] battery_percentage;

wire energy_deficit;
wire energy_surplus;

wire [31:0] runtime;

wire energy_update;

//----------------------------------------------------
// Energy Balance Signals
//----------------------------------------------------

wire [47:0] energy_margin;

wire battery_required;

wire charging_mode;
wire discharging_mode;

wire renewable_mode;

wire emergency_mode;

wire low_battery;

wire energy_balanced;

wire [1:0] operating_mode;

//----------------------------------------------------
// Load Priority Engine Signals
//----------------------------------------------------

wire critical_request;
wire medium_request;
wire low_request;

wire load_shedding;

wire [2:0] priority_level;

wire relay_master_enable;

//----------------------------------------------------
// Emergency Mode Signals
//----------------------------------------------------

wire critical_only;

wire emergency_buzzer;

wire emergency_led;

wire recovery_ready;

wire [2:0] emergency_state;

//--------------------------------------------------
// Fault Priority Signals
//--------------------------------------------------
wire [2:0] highest_fault;

wire shutdown;

wire relay_lock;

wire emergency_request;

wire over_voltage_fault;
wire over_voltage_recovered;

wire over_current_fault;
// FIX 28: hard faults latched until BTN1 (see the latch block below)
reg cv_latched = 1'b0;   // critical over-voltage (>= 15 V, 2 packets)
reg oc_latched = 1'b0;   // over-current (>= 2 A, 2 packets)
reg sc_latched = 1'b0;   // short circuit (>= 3 A, first packet)
wire over_current_recovered;

//--------------------------------------------------
// Node Database Outputs
//--------------------------------------------------

wire [15:0] solar_voltage_db;
wire [15:0] solar_current_db;
wire [15:0] solar_power_db;

wire [15:0] battery_voltage_db;
wire [15:0] battery_current_db;
wire [15:0] battery_power_db;

wire [15:0] load_voltage_db;
wire [15:0] load_current_db;
wire [15:0] load_power_db;

// Solar UART

wire [7:0] solar_rx_byte;
wire solar_rx_valid;

// Battery UART

wire [7:0] battery_rx_byte;
wire battery_rx_valid;

// Load UART

wire [7:0] load_rx_byte;
wire load_rx_valid;


//--------------------------------------------------
// Solar Packet Decoder
//--------------------------------------------------

wire solar_packet_received;

wire [7:0] solar_node_id;

wire [15:0] solar_voltage_data;
wire [15:0] solar_current_data;
wire [15:0] solar_power_data;
wire [15:0] solar_energy_data;

wire [15:0] solar_received_crc;


wire battery_packet_received;

wire [7:0] battery_node_id;

wire [15:0] battery_voltage_data;
wire [15:0] battery_current_data;
wire [15:0] battery_power_data;
wire [15:0] battery_energy_data;

wire [15:0] battery_received_crc;


wire load_packet_received;

wire [7:0] load_node_id;

wire [15:0] load_voltage_data;
wire [15:0] load_current_data;
wire [15:0] load_power_data;
wire [15:0] load_energy_data;

wire [15:0] load_received_crc;

wire solar_validation_error;

wire solar_node_valid;
wire solar_status_valid;

wire battery_validation_error;

wire battery_node_valid;
wire battery_status_valid;

wire load_validation_error;

wire load_node_valid;
wire load_status_valid;

wire solar_crc_error;
wire battery_crc_error;
wire load_crc_error;

// CRC checker outputs
wire [15:0] solar_calculated_crc;
wire [15:0] battery_calculated_crc;
wire [15:0] load_calculated_crc;

wire solar_crc_valid;
wire battery_crc_valid;
wire load_crc_valid;

wire [15:0] solar_voltage;
wire [15:0] solar_current;

wire [15:0] battery_voltage;
wire [15:0] battery_current;

wire [15:0] load_voltage;
wire [15:0] load_current;

wire packet_valid_mux;
wire [7:0] node_id_mux;
wire [15:0] voltage_mux;
wire [15:0] current_mux;
wire [15:0] power_mux;
wire [7:0] status_mux;
wire [15:0] timestamp_mux;

wire [1:0] node_status;

wire [15:0] total_power;

wire solar_frame_error;
wire battery_frame_error;
wire load_frame_error;

wire [7:0] solar_status_db;
wire [7:0] battery_status_db;
wire [7:0] load_status_db;

wire [15:0] energy_mux;

wire packet_received_mux;

wire crc_valid_mux;

wire [2:0] solar_uart_state;

wire [3:0] solar_decoder_count;

// FIX: was an AND of all three nodes, which is never true
assign crc_valid_mux =
    solar_crc_valid |
    battery_crc_valid |
    load_crc_valid;

assign packet_received_mux =
    solar_packet_received |
    battery_packet_received |
    load_packet_received;

// solar_uart_tx (PMODB pin 2) carries the FPGA status frames - see TELEMETRY below
// battery_uart_tx (PMODB pin 4) and load_uart_tx (PMODB pin 8) also carry the
// FPGA status frames - see TELEMETRY below

//--------------------------------------------------
// Node Database Multiplexer
//--------------------------------------------------

//--------------------------------------------------
// FIX: Reset synchroniser (async assert, sync de-assert).
// manual_reset (BTN1) was used directly as an async reset in ~25 modules;
// releasing a bouncing button asynchronously can leave FSMs in different
// states. All modules now use rst_sys.
//--------------------------------------------------
reg [1:0] rst_pipe = 2'b11;
always @(posedge clk or posedge manual_reset)
    if (manual_reset) rst_pipe <= 2'b11;
    else              rst_pipe <= {rst_pipe[0], 1'b0};
wire rst_sys = rst_pipe[1];

//--------------------------------------------------
// FIX: Manual emergency (BTN0) - synchronise and latch.
// Previously the raw button went straight into the emergency FSM, so a
// press only produced emergency for as long as it was held.
// The latch now holds until BTN1 (manual_reset) is pressed.
//--------------------------------------------------
reg [1:0] estop_sync = 2'b00;
reg       estop_latched = 1'b0;
always @(posedge clk)
begin
    estop_sync <= {estop_sync[0], manual_emergency};
    if (rst_sys)            estop_latched <= 1'b0;
    else if (estop_sync[1]) estop_latched <= 1'b1;
end

//--------------------------------------------------
// FIX: Battery level from the battery node itself.
// Battery.ino sends its STORED energy in the energy field (Wh x100,
// capacity 4.44 Wh = 444) and treats SOC <= 20 % as low battery.
// The old low_battery came from accumulated *power* inside the FPGA,
// which is 0 until the first sample -> false emergency on start-up.
// Latched only on a validated battery packet.
//--------------------------------------------------
localparam [15:0] BATTERY_LOW_LIMIT = 16'd89;   // 0.89 Wh = 20 % of 4.44 Wh
reg [15:0] battery_stored_energy;
always @(posedge clk or posedge rst_sys)
    if (rst_sys)                   battery_stored_energy <= 16'd0;
    else if (battery_packet_valid) battery_stored_energy <= battery_energy_data;

wire low_battery_q = battery_data_valid & (battery_stored_energy < BATTERY_LOW_LIMIT);

//--------------------------------------------------
// FIX: Battery current/power are SIGNED (Battery.ino: + = charging,
// - = discharging, two's complement). Treated as unsigned, -0.62 W
// became 65474 and swamped every energy calculation.
// Discharging -> battery is a source  (added to generation).
// Charging    -> battery is a consumer (added to load).
//--------------------------------------------------
wire        battery_discharging = battery_power_db[15];
wire [15:0] battery_power_mag   = battery_discharging ? (~battery_power_db + 16'd1) : battery_power_db;
wire [15:0] battery_source_power = battery_discharging ? battery_power_mag : 16'd0;
wire [15:0] system_load_power    = load_power_db + (battery_discharging ? 16'd0 : battery_power_mag);

//--------------------------------------------------
// FIX: Load decisions on PRESENT power (W x100), not lifetime energy.
// energy_monitor accumulates energy since reset; once solar had run for
// a while the totals said "balanced" forever and nothing was ever shed.
//   generation  = solar + battery discharge
//   consumption = load  + battery charge
// Hysteresis: once in deficit, generation must exceed
// consumption by BALANCE_HYST (0.20 W) before loads are restored, so the
// relays do not chatter when generation ~= consumption.
//--------------------------------------------------
localparam [16:0] BALANCE_HYST = 17'd20;                  // 0.20 W
wire [15:0] load_power_pos = load_power_db[15] ? 16'd0 : load_power_db;   // ignore negative INA219 readings
// FIX (timing): registered, so the sign conversion + adders are not in the
// same clock cycle as the 48-bit compare/subtract in energy_balance.
// The inputs only change ~once per second, so one extra clock is irrelevant.
// (Without this register: WNS -0.061 ns at 125 MHz.)
reg  [16:0] gen_power;
reg  [16:0] cons_power;
always @(posedge clk or posedge rst_sys)
    if (rst_sys) begin
        gen_power  <= 17'd0;
        cons_power <= 17'd0;
    end else begin
        gen_power  <= {1'b0, solar_power_db} + {1'b0, battery_source_power};
        cons_power <= {1'b0, load_power_pos} + (battery_discharging ? 17'd0 : {1'b0, battery_power_mag});
    end
// power_ok holds the hysteresis state itself (depends only on the power
// values). It must NOT be derived from load_shedding: that comes back one
// clock late through two registers and made the decision oscillate.
reg power_ok;
always @(posedge clk or posedge rst_sys)
    if (rst_sys)                                   power_ok <= 1'b1;
    else if (gen_power < cons_power)               power_ok <= 1'b0;   // deficit
    else if (gen_power >= cons_power + BALANCE_HYST) power_ok <= 1'b1; // clear surplus
    // otherwise: inside the band -> hold
reg  [16:0] cons_power_h;
always @(posedge clk or posedge rst_sys)
    if (rst_sys) cons_power_h <= 17'd0;
    else         cons_power_h <= cons_power + (power_ok ? 17'd0 : BALANCE_HYST);
wire        power_deficit_now = (gen_power < cons_power_h);
// battery level for energy_balance: stored energy once the battery has reported
wire [15:0] battery_level_for_balance = battery_data_valid ? battery_stored_energy : 16'hFFFF;

//--------------------------------------------------
// FIX: Packet arbiter.
// The three validators run independently, so two packet_valid pulses can
// land in the same clock. The old OR + priority mux silently dropped the
// lower-priority packet (database never updated, watchdog not refreshed).
// Each node now raises a pending flag and the arbiter grants one per
// clock. Decoder registers hold their values for >1 ms (until the next
// packet completes), so reading them 1-3 clocks later is safe.
//--------------------------------------------------
reg solar_pend, battery_pend, load_pend;
reg db_valid;
reg [1:0] db_sel;      // 0 = solar, 1 = battery, 2 = load

wire grant_solar   = solar_pend;
wire grant_battery = battery_pend & ~solar_pend;
wire grant_load    = load_pend & ~solar_pend & ~battery_pend;

always @(posedge clk or posedge rst_sys)
begin
    if (rst_sys) begin
        solar_pend <= 1'b0; battery_pend <= 1'b0; load_pend <= 1'b0;
        db_valid <= 1'b0;   db_sel <= 2'd0;
    end else begin
        solar_pend   <= solar_packet_valid   | (solar_pend   & ~grant_solar);
        battery_pend <= battery_packet_valid | (battery_pend & ~grant_battery);
        load_pend    <= load_packet_valid    | (load_pend    & ~grant_load);
        db_valid <= grant_solar | grant_battery | grant_load;
        db_sel   <= grant_solar ? 2'd0 : grant_battery ? 2'd1 : 2'd2;
    end
end

assign packet_valid_mux = db_valid;

assign node_id_mux =
    (db_sel == 2'd0) ? solar_node_id :
    (db_sel == 2'd1) ? battery_node_id :
                       load_node_id;

assign voltage_mux =
    (db_sel == 2'd0) ? solar_voltage_data :
    (db_sel == 2'd1) ? battery_voltage_data :
                       load_voltage_data;

assign current_mux =
    (db_sel == 2'd0) ? solar_current_data :
    (db_sel == 2'd1) ? battery_current_data :
                       load_current_data;

assign power_mux =
    (db_sel == 2'd0) ? solar_power_data :
    (db_sel == 2'd1) ? battery_power_data :
                       load_power_data;

assign energy_mux =
    (db_sel == 2'd0) ? solar_energy_data :
    (db_sel == 2'd1) ? battery_energy_data :
                       load_energy_data;

assign status_mux =
    (db_sel == 2'd0) ? solar_status :
    (db_sel == 2'd1) ? battery_status :
                       load_status;

// We aren't using timestamps from the ESP32 yet.
assign timestamp_mux = 16'd0;

assign total_power = solar_power_db + battery_power_db + load_power_db;

assign solar_ok   = solar_communication_ok;
assign battery_ok = battery_communication_ok;
assign load_ok    = load_communication_ok;

assign communication_ok =
    solar_communication_ok &
    battery_communication_ok &
    load_communication_ok;
    
//--------------------------------------------------
// FIX: Relay output polarity.
// The 4-channel relay module is LOW-level trigger (IN = 0 V -> relay ON).
// Inside the design 1 = load ON; the pins are inverted here so that
// fault / reset (relayN_on = 0) drives the pin HIGH = relay OFF.
// Set RELAY_ACTIVE_LOW to 0 for an active-high relay board.
//--------------------------------------------------
localparam RELAY_ACTIVE_LOW = 1'b1;
wire relay1_on, relay2_on, relay3_on;
//--------------------------------------------------
// FIX: Start-up gate.
// After power-up or reset all relays stay OFF until every supervised
// node has delivered at least one valid packet (node_database sets
// *_data_valid on the first packet and clears it only on reset).
// Before this, loads were switched on with no data at all, and shed
// briefly if the load node happened to report before solar.
// If a node never reports, its watchdog times out after 3 s and the
// emergency logic takes over (relays stay off, red LED).
//--------------------------------------------------
wire all_nodes_reported = &( {load_data_valid, battery_data_valid, solar_data_valid} | ~NODE_MASK );
// Delay by 8 clocks (64 ns) so the power-balance -> energy_balance ->
// load_priority_engine -> relay_driver pipeline has settled on the newest
// packet before the relays are released (avoids a one-clock SHED LOW blip).
reg [7:0] startup_pipe;
always @(posedge clk or posedge rst_sys)
    if (rst_sys) startup_pipe <= 8'd0;
    else         startup_pipe <= {startup_pipe[6:0], all_nodes_reported};
wire startup_done = startup_pipe[7];

assign relay1 = (relay1_on & startup_done) ^ RELAY_ACTIVE_LOW;
assign relay2 = (relay2_on & startup_done) ^ RELAY_ACTIVE_LOW;
assign relay3 = (relay3_on & startup_done) ^ RELAY_ACTIVE_LOW;

assign relay_state = {
    relay3_on,
    relay2_on,
    relay1_on
};

assign fault = system_fault;
assign emergency = emergency_active;

assign solar_voltage   = solar_voltage_data;
assign solar_current   = solar_current_data;

assign battery_voltage = battery_voltage_data;
assign battery_current = battery_current_data;

assign load_voltage    = load_voltage_data;
assign load_current    = load_current_data;
/*
assign led_green  = solar_uart_state[0];
assign led_yellow = solar_uart_state[1];
assign led_red    = solar_uart_state[2];
*/
//--------------------------------------------------
// Power Calculator
//--------------------------------------------------

// REMOVED from the build: power_calculator (u_power_calculator)
// Its outputs were not used, so synthesis discarded it anyway.
// Replaced by: the nodes send measured power; the present-power balance (gen_power / cons_power) is computed in this file.
// The source file is kept in the repository for reference.


//--------------------------------------------------
// Communication status
//--------------------------------------------------
/*
communication_status u_communication_status (

    .clk(clk),
    .rst(rst_sys),

    .packet_received(packet_received),
    .packet_valid(packet_valid),

    .crc_error(~crc_valid),
    .validation_error(~packet_valid),

    .solar_timeout(1'b0),
    .battery_timeout(1'b0),
    .load_timeout(1'b0),

    .communication_timeout(timeout),

    .communication_ok(communication_ok),
    .communication_fault(communication_fault),

    .status_code(status_code),

    .valid_packet_count(valid_packet_count),
    .error_count(error_count)

);
*/

communication_status u_communication_status_solar (

    .clk(clk),
    .rst(rst_sys),

    .packet_received(solar_packet_received),
    .packet_valid(solar_packet_valid),

    .crc_error(solar_crc_error),
    .validation_error(solar_validation_error),

    .solar_timeout(1'b0),
    .battery_timeout(1'b0),
    .load_timeout(1'b0),

    .communication_timeout(communication_timeout),

    .communication_ok(solar_communication_ok),
    .communication_fault(solar_communication_fault),

    .status_code(solar_status_code),

    .valid_packet_count(solar_valid_packet_count),
    .error_count(solar_error_count)

);

communication_status u_communication_status_battery (

    .clk(clk),
    .rst(rst_sys),

    .packet_received(battery_packet_received),
    .packet_valid(battery_packet_valid),

    .crc_error(battery_crc_error),
    .validation_error(battery_validation_error),

    .solar_timeout(1'b0),
    .battery_timeout(1'b0),
    .load_timeout(1'b0),

    .communication_timeout(communication_timeout),

    .communication_ok(battery_communication_ok),
    .communication_fault(battery_communication_fault),

    .status_code(battery_status_code),

    .valid_packet_count(battery_valid_packet_count),
    .error_count(battery_error_count)

);

communication_status u_communication_status_load (

    .clk(clk),
    .rst(rst_sys),

    .packet_received(load_packet_received),
    .packet_valid(load_packet_valid),

    .crc_error(load_crc_error),
    .validation_error(load_validation_error),

    .solar_timeout(1'b0),
    .battery_timeout(1'b0),
    .load_timeout(1'b0),

    .communication_timeout(communication_timeout),

    .communication_ok(load_communication_ok),
    .communication_fault(load_communication_fault),

    .status_code(load_status_code),

    .valid_packet_count(load_valid_packet_count),
    .error_count(load_error_count)

);


// REMOVED from the build: load_scheduler (u_load_scheduler)
// Its outputs were not used, so synthesis discarded it anyway.
// Replaced by: load_priority_engine drives relay_driver directly.
// The source file is kept in the repository for reference.


//////////////////////////////////////////////////////////////////////////////////
// GATEWAY SUBSYSTEM
//////////////////////////////////////////////////////////////////////////////////

//--------------------------------------------------
// Gateway FSM
//--------------------------------------------------

// REMOVED from the build: gateway_fsm (u_gateway_fsm)
// Its outputs were not used, so synthesis discarded it anyway.
// Replaced by: packet arbiter + event-driven pipeline (each stage runs when its data arrives).
// The source file is kept in the repository for reference.


//--------------------------------------------------
// Gateway Controller
//--------------------------------------------------

// REMOVED from the build: gateway_controller (u_gateway_controller)
// Its outputs were not used, so synthesis discarded it anyway.
// Replaced by: packet arbiter + event-driven pipeline.
// The source file is kept in the repository for reference.


//--------------------------------------------------
// Gateway Registers
//--------------------------------------------------

gateway_registers u_gateway_registers (

    .clk(clk),
    .rst(rst_sys),

    // Solar Inputs
    .solar_voltage(solar_voltage),
    .solar_current(solar_current),
    .solar_power(solar_power_db),          // was power_calculator output

    // Battery Inputs
    .battery_voltage(battery_voltage),
    .battery_current(battery_current),
    .battery_power(battery_power_db),          // was power_calculator output

    // Load Inputs
    .load_voltage(load_voltage),
    .load_current(load_current),
    .load_power(load_power_db),          // was power_calculator output

    // Node Status
    .solar_ok(solar_ok),
    .battery_ok(battery_ok),
    .load_ok(load_ok),

    // Packet Arrival
    .solar_packet_valid(solar_packet_valid),
    .battery_packet_valid(battery_packet_valid),
    .load_packet_valid(load_packet_valid),

    // System Status
    .relay_state(relay_state),
    .fault(fault),
    .emergency(emergency),

    // Registered Outputs
    .solar_voltage_reg(solar_voltage_reg),
    .solar_current_reg(solar_current_reg),
    .solar_power_reg(solar_power_reg),

    .battery_voltage_reg(battery_voltage_reg),
    .battery_current_reg(battery_current_reg),
    .battery_power_reg(battery_power_reg),

    .load_voltage_reg(load_voltage_reg),
    .load_current_reg(load_current_reg),
    .load_power_reg(load_power_reg),

    .solar_ok_reg(solar_ok_reg),
    .battery_ok_reg(battery_ok_reg),
    .load_ok_reg(load_ok_reg),

    // Packet Counters
    .solar_packet_count(solar_packet_count),
    .battery_packet_count(battery_packet_count),
    .load_packet_count(load_packet_count),

    // Registered System Status
    .relay_state_reg(relay_state_reg),
    .fault_reg(fault_reg),
    .emergency_reg(emergency_reg)

);


//////////////////////////////////////////////////////////////////////////////////
// COMMUNICATION SUBSYSTEM
//////////////////////////////////////////////////////////////////////////////////

//--------------------------------------------------
// Packet Decoder
//--------------------------------------------------

/*packet_decoder u_packet_decoder (

    .clk(clk),
    .rst(rst_sys),

    // UART Interface
    .rx_byte(rx_byte),
    .rx_valid(rx_valid),

    // Packet Status
    .packet_received(packet_received),

    // Decoded Packet
    .node_id(node_id),
    .voltage(voltage),
    .current(current),
    .power(instant_power),
    .energy(total_energy[15:0]),
    .status(status),

    .received_crc(received_crc)

); */
packet_decoder u_packet_decoder_solar (

    .clk(clk),
    .rst(rst_sys),

    .rx_byte(solar_rx_byte),
    .rx_valid(solar_rx_valid),

    .packet_received(solar_packet_received),

    .node_id(solar_node_id),

    .voltage(solar_voltage_data),
    .current(solar_current_data),
    .power(solar_power_data),
    .energy(solar_energy_data),

    .status(solar_status),

    .received_crc(solar_received_crc),
    .debug_count(solar_decoder_count)

);

packet_decoder u_packet_decoder_battery (

    .clk(clk),
    .rst(rst_sys),

    .rx_byte(battery_rx_byte),
    .rx_valid(battery_rx_valid),

    .packet_received(battery_packet_received),

    .node_id(battery_node_id),

    .voltage(battery_voltage_data),
    .current(battery_current_data),
    .power(battery_power_data),
    .energy(battery_energy_data),

    .status(battery_status),

    .received_crc(battery_received_crc)

);

packet_decoder u_packet_decoder_load (

    .clk(clk),
    .rst(rst_sys),

    .rx_byte(load_rx_byte),
    .rx_valid(load_rx_valid),

    .packet_received(load_packet_received),

    .node_id(load_node_id),

    .voltage(load_voltage_data),
    .current(load_current_data),
    .power(load_power_data),
    .energy(load_energy_data),

    .status(load_status),

    .received_crc(load_received_crc)

);

//--------------------------------------------------
// CRC16 Checker
//--------------------------------------------------
/*
crc16_checker u_crc16_checker (

    .clk(clk),
    .rst(rst_sys),

    .packet_received(packet_received),

    .node_id(node_id),

    .voltage(voltage),
    .current(current),

    .power(instant_power),
    .energy(total_energy[15:0]),

    .status(status),

    .received_crc(received_crc),

    .calculated_crc(calculated_crc),
    .crc_valid(crc_valid),
    .crc_error(crc_error)

);
*/
crc16_checker u_crc16_checker_solar (

    .clk(clk),
    .rst(rst_sys),

    .packet_received(solar_packet_received),

    .node_id(solar_node_id),

    .voltage(solar_voltage_data),
    .current(solar_current_data),

    .power(solar_power_data),
    .energy(solar_energy_data),

    .status(solar_status),

    .received_crc(solar_received_crc),

    .calculated_crc(solar_calculated_crc),
    .crc_valid(solar_crc_valid),
    .crc_error(solar_crc_error)

);

crc16_checker u_crc16_checker_battery (

    .clk(clk),
    .rst(rst_sys),

    .packet_received(battery_packet_received),

    .node_id(battery_node_id),

    .voltage(battery_voltage_data),
    .current(battery_current_data),

    .power(battery_power_data),
    .energy(battery_energy_data),

    .status(battery_status),

    .received_crc(battery_received_crc),

    .calculated_crc(battery_calculated_crc),
    .crc_valid(battery_crc_valid),
    .crc_error(battery_crc_error)

);

crc16_checker u_crc16_checker_load (

    .clk(clk),
    .rst(rst_sys),

    .packet_received(load_packet_received),

    .node_id(load_node_id),

    .voltage(load_voltage_data),
    .current(load_current_data),

    .power(load_power_data),
    .energy(load_energy_data),

    .status(load_status),

    .received_crc(load_received_crc),

    .calculated_crc(load_calculated_crc),
    .crc_valid(load_crc_valid),
    .crc_error(load_crc_error)

);
//--------------------------------------------------
// Packet Validator
//--------------------------------------------------
/*
packet_validator u_packet_validator (

    .clk(clk),
    .rst(rst_sys),

    .packet_received(packet_received),

    .node_id(node_id),
    .status(status),

    .crc_valid(crc_valid),
    .crc_error(crc_error),

    .packet_valid(packet_valid),
    .validation_error(validation_error),

    .node_valid(node_valid),
    .status_valid(status_valid)

);
*/
packet_validator #(.EXPECTED_NODE(8'h01)) u_packet_validator_solar (

    .clk(clk),
    .rst(rst_sys),

    .packet_received(solar_packet_received),

    .node_id(solar_node_id),
    .status(solar_status),

    .crc_valid(solar_crc_valid),
    .crc_error(solar_crc_error),

    .packet_valid(solar_packet_valid),
    .validation_error(solar_validation_error),

    .node_valid(solar_node_valid),
    .status_valid(solar_status_valid)

);

packet_validator #(.EXPECTED_NODE(8'h02)) u_packet_validator_battery (

    .clk(clk),
    .rst(rst_sys),

    .packet_received(battery_packet_received),

    .node_id(battery_node_id),
    .status(battery_status),

    .crc_valid(battery_crc_valid),
    .crc_error(battery_crc_error),

    .packet_valid(battery_packet_valid),
    .validation_error(battery_validation_error),

    .node_valid(battery_node_valid),
    .status_valid(battery_status_valid)

);

packet_validator #(.EXPECTED_NODE(8'h03)) u_packet_validator_load (

    .clk(clk),
    .rst(rst_sys),

    .packet_received(load_packet_received),

    .node_id(load_node_id),
    .status(load_status),

    .crc_valid(load_crc_valid),
    .crc_error(load_crc_error),

    .packet_valid(load_packet_valid),
    .validation_error(load_validation_error),

    .node_valid(load_node_valid),
    .status_valid(load_status_valid)

);
//--------------------------------------------------
// Node Scheduler
//--------------------------------------------------

// REMOVED from the build: node_scheduler (u_node_scheduler)
// Its outputs were not used, so synthesis discarded it anyway.
// Replaced by: independent per-node watchdogs in timeout_manager (nodes transmit on their own UARTs; no polling).
// The source file is kept in the repository for reference.


//--------------------------------------------------
// Timeout Manager
//--------------------------------------------------

timeout_manager #(
    .NODE_MASK(NODE_MASK)          // set once, at the top of this file
) u_timeout_manager (

    .clk(clk),
    .rst(rst_sys),

    .current_node(8'd0),                 // node_scheduler removed; input unused since fix 3

    .packet_valid(packet_valid_mux),
    .received_node_id(node_id_mux),

    .solar_timeout(solar_timeout),
    .battery_timeout(battery_timeout),
    .load_timeout(load_timeout),

    .communication_timeout(communication_timeout)

);

//////////////////////////////////////////////////////////////////////////////////
// MONITORING SUBSYSTEM
//////////////////////////////////////////////////////////////////////////////////

//--------------------------------------------------
// Node Database
//--------------------------------------------------

node_database u_node_database (

    .clk(clk),
    .rst(rst_sys),

    .packet_valid(packet_valid_mux),

    .node_id(node_id_mux),

    .voltage(voltage_mux),
    .current(current_mux),
    .power(power_mux),

    .status(status_mux),

    .timestamp(timestamp_mux),

    //--------------------------------------------------------
    // Solar
    //--------------------------------------------------------

    .solar_voltage(solar_voltage_db),
    .solar_voltage_prev(solar_voltage_prev),

    .solar_current(solar_current_db),
    .solar_current_prev(solar_current_prev),

    .solar_power(solar_power_db),
    .solar_power_prev(solar_power_prev),

    .solar_status(solar_status_db),
    .solar_timestamp(solar_timestamp),

    .solar_data_valid(solar_data_valid),

    .solar_updates(solar_updates),

    //--------------------------------------------------------
    // Battery
    //--------------------------------------------------------

    .battery_voltage(battery_voltage_db),
    .battery_voltage_prev(battery_voltage_prev),

    .battery_current(battery_current_db),
    .battery_current_prev(battery_current_prev),

    .battery_power(battery_power_db),
    .battery_power_prev(battery_power_prev),

    .battery_status(battery_status_db),
    .battery_timestamp(battery_timestamp),

    .battery_data_valid(battery_data_valid),

    .battery_updates(battery_updates),

    //--------------------------------------------------------
    // Load
    //--------------------------------------------------------

    .load_voltage(load_voltage_db),
    .load_voltage_prev(load_voltage_prev),

    .load_current(load_current_db),
    .load_current_prev(load_current_prev),

    .load_power(load_power_db),
    .load_power_prev(load_power_prev),

    .load_status(load_status_db),
    .load_timestamp(load_timestamp),

    .load_data_valid(load_data_valid),

    .load_updates(load_updates)

);
//--------------------------------------------------
// Node Health Monitor
//--------------------------------------------------

node_health_monitor u_node_health_monitor (

    .clk(clk),
    .rst(rst_sys),

    //------------------------------------------------
    // Solar
    //------------------------------------------------

    .solar_online(solar_data_valid),

    .solar_voltage(solar_voltage_db),
    .solar_current(solar_current_db),
    .solar_power(solar_power_db),
    .solar_power_prev(solar_power_prev),
    .solar_timestamp(solar_timestamp),
    .solar_status(solar_status_db),

    //------------------------------------------------
    // Battery
    //------------------------------------------------

    .battery_online(battery_data_valid),

    .battery_voltage(battery_voltage_db),
    .battery_current(battery_current_db),
    .battery_power(battery_power_db),
    .battery_power_prev(battery_power_prev),
    .battery_timestamp(battery_timestamp),
    .battery_status(battery_status_db),

    //------------------------------------------------
    // Load
    //------------------------------------------------

    .load_online(load_data_valid),

    .load_voltage(load_voltage_db),
    .load_current(load_current_db),
    .load_power(load_power_db),
    .load_power_prev(load_power_prev),
    .load_timestamp(load_timestamp),
    .load_status(load_status_db),

    //------------------------------------------------
    // Outputs
    //------------------------------------------------

    .solar_health(solar_health),
    .battery_health(battery_health),
    .load_health(load_health),

    .system_health(system_health),

    .fault_counter(fault_counter)

);



//--------------------------------------------------
// Energy Monitor
//--------------------------------------------------

// REMOVED from the build: energy_monitor (u_energy_monitor)
// Its outputs were not used, so synthesis discarded it anyway.
// Replaced by: present-power balance feeding energy_balance (fix 15).
// The source file is kept in the repository for reference.

//////////////////////////////////////////////////////////////////////////////////
// ENERGY MANAGEMENT SUBSYSTEM
//////////////////////////////////////////////////////////////////////////////////

//--------------------------------------------------
// Energy Balance
//--------------------------------------------------

energy_balance #(
    .LOW_BATTERY_LIMIT(48'd89),   // 0.89 Wh = 20 % of 4.44 Wh (same as low_battery_q)
    .EMERGENCY_LIMIT  (48'd89)    // battery low AND deficit -> critical only
) u_energy_balance (

    .clk(clk),
    .rst(rst_sys),

    //----------------------------------------------------
    // Inputs
    //----------------------------------------------------

    // FIX: present power instead of lifetime energy (see power block above)
    .solar_energy({32'd0, solar_power_db}),
    .battery_energy({32'd0, battery_level_for_balance}),   // stored Wh x100
    .load_energy({32'd0, load_power_pos}),

    .total_generated_energy({31'd0, gen_power}),
    .total_consumed_energy({31'd0, cons_power_h}),

    .energy_deficit(power_deficit_now),
    .energy_surplus(~power_deficit_now),

    //----------------------------------------------------
    // Outputs
    //----------------------------------------------------

    .energy_margin(energy_margin),

    .battery_required(battery_required),

    .charging_mode(charging_mode),
    .discharging_mode(discharging_mode),

    .renewable_mode(renewable_mode),

    .emergency_mode(emergency_mode),

    .low_battery(low_battery),

    .energy_balanced(energy_balanced),

    .operating_mode(operating_mode)

);

//--------------------------------------------------
// Load Priority Engine
//--------------------------------------------------

load_priority_engine u_load_priority_engine (

    .clk(clk),
    .rst(rst_sys),

    //----------------------------------------------------
    // System Status
    //----------------------------------------------------

    .energy_balanced(energy_balanced),
    .battery_required(battery_required),
    .emergency_mode(emergency_mode),
    .low_battery(low_battery_q),

    .energy_margin(energy_margin),

    //----------------------------------------------------
    // Load Requests
    //----------------------------------------------------

    //----------------------------------------------------
    // Outputs
    //----------------------------------------------------

    .critical_enable(critical_enable),
    .medium_enable(medium_enable),
    .low_enable(low_enable),

    .load_shedding(load_shedding),

    .priority_level(priority_level)

);

//--------------------------------------------------
// Relay Decision Unit
//--------------------------------------------------



//--------------------------------------------------
// Emergency Mode
//--------------------------------------------------

emergency_mode u_emergency_mode (

    .clk(clk),
    .rst(rst_sys),

    //----------------------------------------------------
    // Emergency Inputs
    //----------------------------------------------------

    .low_battery(low_battery_q),
    .over_voltage(cv_latched),          // FIX 28: latched hard faults
    .over_current(oc_latched),
    .node_failure(node_fault),
    .communication_failure(communication_timeout),
    .manual_emergency(estop_latched),

    //----------------------------------------------------
    // Outputs
    //----------------------------------------------------

    .emergency_active(emergency_active),

    .critical_only(critical_only),

    .emergency_buzzer(emergency_buzzer),

    .emergency_led(emergency_led),

    .recovery_ready(recovery_ready),

    .emergency_state(emergency_state)

);

//--------------------------------------------------
// Fault Priority
//--------------------------------------------------

fault_priority u_fault_priority (

    .clk(clk),
    .rst(rst_sys),

    //--------------------------------------------------
    // Fault Inputs
    //--------------------------------------------------

    .short_circuit(sc_latched),         // FIX 28: latched, so the fault code
    .over_current(oc_latched),          //   still shows what tripped until BTN1
    .over_voltage(cv_latched),
    .node_failure(node_fault),
    .communication_failure(communication_timeout),
    .low_battery(low_battery_q),
    .energy_deficit(power_deficit_now),   // FIX: present-power deficit (was lifetime energy)

    //--------------------------------------------------
    // Outputs
    //--------------------------------------------------

    .highest_fault(highest_fault),

    .fault_code(fault_code),

    .shutdown(shutdown),

    .relay_lock(relay_lock),

    .emergency_request(emergency_request)

);

//////////////////////////////////////////////////////////////////////////////////
// PROTECTION SUBSYSTEM
//////////////////////////////////////////////////////////////////////////////////

//--------------------------------------------------
// Over Voltage Detector
//--------------------------------------------------

// FIX: thresholds in ESP32 packet units (voltage x100 = centivolts).
// Defaults were 240/260, so the load node's normal 5.00 V (=500)
// tripped critical_voltage immediately. Limits match Load.ino (15 V).
//--------------------------------------------------
// FIX: one-clock strobe when a new LOAD reading has landed in node_database
// (it writes on db_valid; the new value is visible one clock later).
// The protection filters below count packets with it, not clock cycles.
//--------------------------------------------------
reg load_sample;
always @(posedge clk or posedge rst_sys)
    if (rst_sys) load_sample <= 1'b0;
    else         load_sample <= db_valid && (db_sel == 2'd2);

over_voltage #(
    .WARNING_LEVEL (16'd1300),   // 13.00 V
    .CRITICAL_LEVEL(16'd1500),   // 15.00 V
    .FILTER_COUNT  (2)           // 2 load packets in a row (~2 s) before a trip
) u_over_voltage (

    .clk(clk),
    .rst(rst_sys),

    .sample(load_sample),

    .voltage(load_voltage_db),

    .warning(warning_voltage),
    .over_voltage(over_voltage_fault),
    .critical_voltage(critical_voltage),
    .recovered(over_voltage_recovered)

);

//--------------------------------------------------
// Over Current Detector
//--------------------------------------------------

// FIX: thresholds in ESP32 packet units (current x1000 = mA).
// Defaults were 10/15/20, so the load node's normal 0.200 A (=200)
// was read as a short circuit. Limits match Load.ino (2 A).
over_current #(
    .WARNING_LEVEL    (16'd1500),   // 1.5 A
    .OVERCURRENT_LEVEL(16'd2000),   // 2.0 A
    .SHORT_LEVEL      (16'd3000),   // 3.0 A  (short: trips on the first packet)
    .FILTER_COUNT     (2)           // over-current: 2 packets in a row
) u_over_current (

    .clk(clk),
    .rst(rst_sys),

    .sample(load_sample),

    .current(load_current_db),

    .warning(warning_current),
    .over_current(over_current_fault),
    .short_circuit(short_circuit),
    .recovered(over_current_recovered)

);

//--------------------------------------------------
// FIX 28: Latch the dangerous (hard) faults until BTN1.
// over_voltage / over_current clear their outputs as soon as a normal
// packet arrives. With a real short the relays would cut the load, the
// current would fall to zero, the next packet would read "normal" and the
// relays would switch straight back into the fault. Like the E-stop, a
// hard fault now stays latched (all relays off) until BTN1 resets the
// system. The detectors themselves are unchanged, so a single noisy
// packet still does not trip (2-packet filter). Soft faults (node lost,
// low battery) still recover automatically.
//--------------------------------------------------
// (cv_latched / oc_latched / sc_latched are declared with the wires above)
always @(posedge clk or posedge rst_sys)
    if (rst_sys) begin
        cv_latched <= 1'b0;
        oc_latched <= 1'b0;
        sc_latched <= 1'b0;
    end else begin
        if (critical_voltage)   cv_latched <= 1'b1;
        if (over_current_fault) oc_latched <= 1'b1;
        if (short_circuit)      sc_latched <= 1'b1;
    end

//--------------------------------------------------
// Node Failure Detector
//--------------------------------------------------

node_failure u_node_failure (

    .clk(clk),
    .rst(rst_sys),

    .heartbeat(packet_received_mux),

    .packet_valid(packet_valid_mux),

    .crc_valid(crc_valid_mux),

    .node_timeout(communication_timeout),

    .node_failure(node_fault),

    .communication_failure(communication_failure),

    .node_recovered(),

    .node_status(node_status)

);

//--------------------------------------------------
// Protection Controller
//--------------------------------------------------

//--------------------------------------------------
// FIX: Two-level emergency.
//  HARD (trip_relay -> ALL relays off):
//      manual emergency (BTN0, latched), short circuit,
//      over-current, critical over-voltage.
//  SOFT (emergency_active only -> relay_driver keeps CRITICAL load on,
//        sheds medium + low):
//      node lost / communication failure, low battery.
// Before this change node failure and every emergency drove trip_relay,
// so the "critical only" branch in relay_driver could never run.
// Node failure still raises emergency_active (red LED, buzzer) via
// emergency_mode; it just no longer forces a hard trip.
//--------------------------------------------------
protection_controller u_protection_controller (

    .clk(clk),
    .rst(rst_sys),

    .warning_voltage(warning_voltage),
    .critical_voltage(cv_latched),       // FIX 28: latched until BTN1

    .warning_current(warning_current),
    .over_current(oc_latched),
    .short_circuit(sc_latched),

    .node_failure(1'b0),             // soft: handled by emergency_mode
    .communication_failure(1'b0),    // soft: handled by emergency_mode

    .emergency_request(estop_latched),   // hard: only the manual E-stop

    .trip_relay(trip_relay),

    .buzzer_enable(),

    .warning_led(),

    .system_fault(system_fault),

    .dashboard_alarm(dashboard_alarm),

    .allow_recovery(allow_recovery),

    .fault_level(fault_level)

);

//--------------------------------------------------
// Recovery Controller
//--------------------------------------------------

recovery_controller u_recovery_controller (

    .clk(clk),
    .rst(rst_sys),

    .system_fault(system_fault),

    .trip_relay(trip_relay),

    .node_failure(node_fault),

    .communication_failure(communication_failure),

    .over_voltage(cv_latched),

    .over_current(oc_latched),

    .short_circuit(sc_latched),

    .manual_reset(manual_reset),

    .recovery_enable(recovery_enable),

    .restore_relays(restore_relays),

    .system_ready(),

    .recovery_complete(),

    .recovery_state()

);



//////////////////////////////////////////////////////////////////////////////////
// INTERFACE SUBSYSTEM
//////////////////////////////////////////////////////////////////////////////////

//--------------------------------------------------
// Relay Driver
//--------------------------------------------------

relay_driver u_relay_driver (

    .clk(clk),
    .rst(rst_sys),

    .critical_enable(critical_enable),
    .medium_enable(medium_enable),
    .low_enable(low_enable),

    .trip_relay(trip_relay),

    .restore_relays(restore_relays),

    .emergency_active(emergency_active),

    .relay1(relay1_on),
    .relay2(relay2_on),
    .relay3(relay3_on),

    .relay_status(relay_status)

);

//--------------------------------------------------
// Buzzer Driver
//--------------------------------------------------

//--------------------------------------------------
// TEST AID: mirror the buzzer pattern on the yellow LED (LD1) so it can be
// seen before the buzzer transistor circuit is built.
// Set BUZZER_ON_YELLOW_LED = 0 to give LD1 back to status_led (warning blink).
//--------------------------------------------------
localparam BUZZER_ON_YELLOW_LED = 1'b1;
wire led_yellow_status;
assign led_yellow = BUZZER_ON_YELLOW_LED ? buzzer : led_yellow_status;

buzzer_driver u_buzzer_driver (

    .clk(clk),
    .rst(rst_sys),

    .warning(warning_voltage || warning_current),

    .major_fault(system_fault),

    // FIX: hard trip (E-stop, short, over-current, critical over-voltage)
    // = continuous tone; soft emergency = fast beeps (see buzzer_driver.v)
    .critical_fault(trip_relay),   // FIX 28: trip_relay already holds every latched hard fault

    .emergency_active(emergency_active),

    .buzzer(buzzer)

);

//--------------------------------------------------
// Status LED
//--------------------------------------------------
wire nodes_online_all = &( { load_data_valid    & ~load_timeout,
                             battery_data_valid & ~battery_timeout,
                             solar_data_valid   & ~solar_timeout } | ~NODE_MASK );

status_led u_status_led (

    .clk(clk),
    .rst(rst_sys),

    .warning(warning_voltage || warning_current),

    .system_fault(system_fault),

    .emergency_active(emergency_active),

    // FIX: LD3 (blue) = every supervised node online now and no comm errors
    .communication_ok(communication_ok & nodes_online_all),

    .node_failure(node_fault),

    .led_green(led_green),
    .led_yellow(led_yellow_status),   // replaced below while testing the buzzer
    .led_red(led_red),
    .led_blue(led_blue)

);
//--------------------------------------------------
// UART Receiver
//--------------------------------------------------
uart_receiver uart_solar (

    .clk(clk),
    .rst(rst_sys),

    .uart_rx(solar_uart_rx),

    .rx_byte(solar_rx_byte),
    .rx_valid(solar_rx_valid),
    .debug_state(solar_uart_state),
    .frame_error(solar_frame_error)

);

uart_receiver uart_battery (

    .clk(clk),
    .rst(rst_sys),

    .uart_rx(battery_uart_rx),

    .rx_byte(battery_rx_byte),
    .rx_valid(battery_rx_valid),
    .frame_error(battery_frame_error)

);

uart_receiver uart_load (

    .clk(clk),
    .rst(rst_sys),

    .uart_rx(load_uart_rx),

    .rx_byte(load_rx_byte),
    .rx_valid(load_rx_valid),
    .frame_error(load_frame_error)

);

//--------------------------------------------------
// Dashboard Interface
//--------------------------------------------------

//--------------------------------------------------
// TELEMETRY: FPGA status frame -> UART -> solar ESP32 (GPIO16 / RX2)
// After every stored node packet, dashboard_interface sends an 18-byte frame
// (format in dashboard_interface.v). This makes dashboard_interface,
// fault_priority, node_health_monitor and gateway_registers part of the
// working design instead of being removed by synthesis.
//--------------------------------------------------
wire       telemetry_tx;
wire       telemetry_busy;

wire [7:0] status_flags = {
    relay3_on & startup_done,      // [7] low-priority relay on
    relay2_on & startup_done,      // [6] medium relay on
    relay1_on & startup_done,      // [5] critical relay on
    emergency_active,              // [4]
    trip_relay,                    // [3] hard trip
    node_fault,                    // [2]
    startup_done,                  // [1]
    estop_latched                  // [0]
};

wire [7:0] status_health = {
    system_health, load_health, battery_health, solar_health,
    1'b0,
    // FIX: "online" = has reported AND is talking now (watchdog not expired);
    // before it only meant "has reported at least once since reset".
    load_data_valid    & ~load_timeout,
    battery_data_valid & ~battery_timeout,
    solar_data_valid   & ~solar_timeout
};

dashboard_interface u_dashboard_interface (

    .clk(clk),
    .rst(rst_sys),

    .packet_send(db_valid),                 // one frame per stored packet
    .node_id(node_id_mux),
    .voltage(voltage_mux),
    .current(current_mux),
    .power(power_mux),
    .battery_energy(battery_stored_energy),
    .fault_code(fault_code),                // from fault_priority
    .flags(status_flags),
    .health(status_health),                 // from node_health_monitor
    .solar_count(solar_packet_count),       // from gateway_registers
    .battery_count(battery_packet_count),
    .load_count(load_packet_count),

    .tx_busy(telemetry_busy),

    .uart_data(uart_data),
    .uart_valid(uart_valid),
    .packet_ready(packet_ready)

);

uart_transmitter u_telemetry_tx (
    .clk(clk),
    .rst(rst_sys),
    .tx_start(uart_valid),
    .tx_data(uart_data),
    .tx(telemetry_tx),
    .tx_busy(telemetry_busy)
);

// Same status frames on all three ESP32 return lines, so any node can show them.
assign solar_uart_tx   = telemetry_tx;   // PMODB pin 2 -> solar   ESP32 GPIO16
assign battery_uart_tx = telemetry_tx;   // PMODB pin 4 -> battery ESP32 GPIO16
assign load_uart_tx    = telemetry_tx;   // PMODB pin 8 -> load    ESP32 GPIO16


endmodule
