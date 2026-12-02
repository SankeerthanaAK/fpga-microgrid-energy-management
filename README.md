# FPGA-Based Distributed Renewable Energy Management and Protection System for Community Microgrids

A hardware gateway for a small solar + battery microgrid. Three ESP32 nodes report voltage, current, power and energy to a **PYNQ-Z2 (Zynq XC7Z020) FPGA**, which checks every packet, balances generation against consumption, switches three priority-ordered loads through a relay module, and trips all loads on dangerous faults. Every decision is made in Verilog in the FPGA's programmable logic (PL). The ARM processor is not used.

<p align="center">
  <img src="docs/images/prototype.jpg" width="420" alt="Hardware prototype">
</p>

## Highlights

- **25 Verilog modules** running at **125 MHz**. Timing is met with WNS +0.245 ns, and the design uses only **1,443 LUTs (2.7 %)** and **1,196 registers (1.1 %)**, with no BRAM or DSP slices.
- **One UART link per node** at 115200 baud. Each 13-byte packet carries a **CRC-16-CCITT** checksum, and the gateway also checks that the node ID matches the port it arrived on.
- **A 3 s watchdog for each node.** A lost node keeps only the critical load on and recovers automatically when the node returns.
- **Load shedding based on present power, with a 0.2 W hysteresis band.**
  - The low-priority load is shed first.
  - The medium-priority load is also shed when the deficit reaches 1 W or more.
  - The critical load is never shed for lack of power.
- **Two-level protection.**
  - Over-voltage, over-current, short circuit and E-stop switch **all loads off**.
  - These hard faults stay **latched until the operator presses reset**, so the loads never switch back on into a fault.
- **Two-way link.** The FPGA returns an **18-byte status frame** to every node, and each node shows it on its Serial Monitor.
- **7 self-checking testbenches**, all passing. Every hardware test on the prototype also passed.

## Architecture

<p align="center">
  <img src="docs/images/architecture.png" width="620" alt="System architecture">
</p>

| Node | Role | Measurements |
|---|---|---|
| Solar (ID 0x01) | Generation | Simulated in firmware (`d` toggles darkness) |
| Battery (ID 0x02) | Storage, signed power | Simulated in firmware (`l` toggles low battery) |
| Load (ID 0x03) | Load bus | Real INA219 over I²C (`v`, `c`, `s`, `n` fault-test commands) |

The **FPGA drives the relays directly**. The ESP32s only measure, report and display.

## Wiring

![Wiring diagram](docs/images/wiring_diagram.png)

| Signal | FPGA pin | Pmod | Connects to |
|---|---|---|---|
| `solar_uart_rx` / `solar_uart_tx` | W14 / Y14 | JB1 / JB2 | Solar ESP32 TX2 (GPIO17) / RX2 (GPIO16) |
| `battery_uart_rx` / `battery_uart_tx` | T11 / T10 | JB3 / JB4 | Battery ESP32 TX2 / RX2 |
| `load_uart_rx` / `load_uart_tx` | V16 / W16 | JB7 / JB8 | Load ESP32 TX2 / RX2 |
| `relay1` (critical) | V12 | JB9 | Relay IN1 – 5 V fan |
| `relay2` (medium) | W13 | JB10 | Relay IN2 – LED + 330 Ω |
| `relay3` (low) | Y18 | JA1 | Relay IN3 – LED + 330 Ω |
| `buzzer` | Y19 | JA2 | 1 kΩ → BC547 base (5 V active buzzer, 1N4148 across it) |
| `manual_emergency` / `manual_reset` | D19 / D20 | BTN0 / BTN1 | E-stop / reset |
| Status LEDs | R14 / P14 / N16 / M14 | LD0–LD3 | Normal / buzzer / emergency / all nodes online |

**Power:**
- The PYNQ-Z2 runs from a 12 V adapter.
- A 5 V / 3 A USB-C charger powers the load ESP32. Its VIN pin feeds the 5 V load rail, which supplies the relay coils (JD-VCC) and, through the INA219, the loads.
- The relay inputs are powered from the FPGA's 3.3 V Pmod VCC, with the VCC–JD-VCC jumper removed.
- **All grounds are common.**

## Communication

**Node → FPGA: 13-byte measurement packet**, sent once per second (115200 baud, 8N1).

| Byte | Field | Encoding |
|---|---|---|
| 0 | Start | `0xAA` |
| 1 | Node ID | `0x01` solar, `0x02` battery, `0x03` load |
| 2–3 | Voltage | unsigned, V × 100 |
| 4–5 | Current | signed, A × 1000 |
| 6–7 | Power | signed, W × 100 |
| 8–9 | Energy | unsigned, Wh × 100 |
| 10 | Status | `0x01` valid reading |
| 11–12 | CRC | CRC-16-CCITT (poly 0x1021, init 0xFFFF) over bytes 1–10 |

All 16-bit fields are sent high byte first. For example, a load-node packet carrying 5.00 V, 0.200 A, 1.00 W and 0.25 Wh is sent as:
`AA 03 01 F4 00 C8 00 64 00 19 01 70 AE`

**FPGA → nodes: 18-byte status frame**, sent after every stored packet.

| Bytes | Contents |
|---|---|
| 0 | `0xA5` (start) |
| 1–9 | Values of the node that triggered the frame, plus the stored battery energy |
| 10 | Fault code |
| 11 | Relay and emergency flags |
| 12 | Node health and online bits |
| 13–15 | Packet counters |
| 16 | XOR of bytes 1–15 |
| 17 | `0x5A` (end) |

## Fault response

| Condition | Detection | Loads (C / M / L) | Clears |
|---|---|---|---|
| Deficit < 1 W | Power balance | on / on / off | Automatically |
| Deficit ≥ 1 W | Power balance | on / off / off | Automatically |
| Node lost | No valid packet for 3 s | on / off / off | Automatically |
| Low battery (< 20 %) | Stored energy < 0.89 Wh | on / off / off | Automatically |
| Over-voltage (> 15 V) | 2 consecutive packets | all off | **Reset (BTN1)** |
| Over-current (> 2 A) | 2 consecutive packets | all off | **Reset (BTN1)** |
| Short circuit (≥ 3 A) | First packet | all off | **Reset (BTN1)** |
| E-stop (BTN0) | Button | all off | **Reset (BTN1)** |

C, M and L are the critical, medium- and low-priority loads.

## Results

| Parameter | Result |
|---|---|
| Clock | 125 MHz |
| WNS / WHS | +0.245 ns / +0.042 ns (0 failing endpoints of 3,266) |
| LUTs / registers | 1,443 (2.7 %) / 1,196 (1.1 %) |
| BRAM / DSP | 0 / 0 |

Simulation of `tb_three_nodes`, redrawn from the simulation log, showing a lost node, the over-voltage trip and latch, spike rejection, the short-circuit latch and E-stop:

![Simulation waveform](docs/images/simulation_waveform.png)

## Repository layout

```
rtl/            25 Verilog modules (top: distributed_microgrid_top.v)
sim/            7 self-checking testbenches + run_all.sh
constraints/    pynq_z2.xdc (pin map for the PYNQ-Z2)
firmware/       Arduino sketches for the Solar, Battery and Load ESP32 nodes
docs/images/    Architecture, wiring diagram, prototype photo, results
```

## Getting started

**Simulate** (needs [Icarus Verilog](https://steveicarus.github.io/iverilog/)):

```bash
bash sim/run_all.sh
```

The testbenches send real 115200 baud UART frames. They shorten only the long timers: the watchdog runs at 3 ms instead of 3 s, and the buzzer patterns are sped up.

**Build the FPGA bitstream** (Vivado, tested with 2025.2):
1. Create an RTL project for part `xc7z020clg400-1`, or use the PYNQ-Z2 board file.
2. Add `rtl/*.v` as design sources, `sim/*.v` as simulation sources, and `constraints/pynq_z2.xdc` as constraints.
3. Set `distributed_microgrid_top` as the top module, then run synthesis, implementation and bitstream generation.

**Program the ESP32 nodes** (Arduino IDE, ESP32 board package):
1. Install the **Adafruit INA219** library for the load node.
2. Open each sketch in `firmware/`. Each one is in its own folder, as the Arduino IDE requires.
3. Upload each sketch to its board, and open the Serial Monitor at **115200 baud**.

**Serial commands:**

| Node | Command | Effect |
|---|---|---|
| All nodes | `q` | Hide or show the node's own output |
| All nodes | `h` | Help |
| Solar | `d` | Toggle darkness (solar about 0 W, which triggers load shedding) |
| Battery | `l` | Toggle low battery (reports 0.80 Wh, critical load only) |
| Load | `v` | Over-voltage (16 V) |
| Load | `c` | Over-current (2.5 A) |
| Load | `s` | Short circuit (3.5 A) |
| Load | `n` | Back to normal readings |

## Team

Capstone project, School of Electronics Engineering (SENSE), VIT-AP University.

- A.K. Sankeerthana
- Athika J
- Moningi Vainavi

**Guide:** Dr. Pillutla Siva Ramakrishna
