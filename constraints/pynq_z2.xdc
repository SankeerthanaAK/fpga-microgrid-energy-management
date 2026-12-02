set_property PACKAGE_PIN H16 [get_ports clk]
set_property IOSTANDARD LVCMOS33 [get_ports clk]
create_clock -period 8.000 -name sys_clk [get_ports clk]

set_property PACKAGE_PIN D20 [get_ports manual_reset]
set_property IOSTANDARD LVCMOS33 [get_ports manual_reset]

set_property PACKAGE_PIN R14 [get_ports led_green]
set_property IOSTANDARD LVCMOS33 [get_ports led_green]

set_property PACKAGE_PIN P14 [get_ports led_yellow]
set_property IOSTANDARD LVCMOS33 [get_ports led_yellow]

set_property PACKAGE_PIN N16 [get_ports led_red]
set_property IOSTANDARD LVCMOS33 [get_ports led_red]

set_property PACKAGE_PIN M14 [get_ports led_blue]
set_property IOSTANDARD LVCMOS33 [get_ports led_blue]

###################################################
# PMOD JB UART Connections
###################################################

# Solar ESP32
set_property PACKAGE_PIN W14 [get_ports solar_uart_rx]
set_property IOSTANDARD LVCMOS33 [get_ports solar_uart_rx]

set_property PACKAGE_PIN Y14 [get_ports solar_uart_tx]
set_property IOSTANDARD LVCMOS33 [get_ports solar_uart_tx]

# Battery ESP32
set_property PACKAGE_PIN T11 [get_ports battery_uart_rx]
set_property IOSTANDARD LVCMOS33 [get_ports battery_uart_rx]

set_property PACKAGE_PIN T10 [get_ports battery_uart_tx]
set_property IOSTANDARD LVCMOS33 [get_ports battery_uart_tx]

# Load ESP32
set_property PACKAGE_PIN V16 [get_ports load_uart_rx]
set_property IOSTANDARD LVCMOS33 [get_ports load_uart_rx]

set_property PACKAGE_PIN W16 [get_ports load_uart_tx]
set_property IOSTANDARD LVCMOS33 [get_ports load_uart_tx]

set_property PACKAGE_PIN D19 [get_ports manual_emergency]
set_property IOSTANDARD LVCMOS33 [get_ports manual_emergency]

# Relay 1
set_property PACKAGE_PIN V12 [get_ports relay1]
set_property IOSTANDARD LVCMOS33 [get_ports relay1]

# Relay 2
set_property PACKAGE_PIN W13 [get_ports relay2]
set_property IOSTANDARD LVCMOS33 [get_ports relay2]

# Relay 3
set_property PACKAGE_PIN Y18 [get_ports relay3]
set_property IOSTANDARD LVCMOS33 [get_ports relay3]

# Buzzer
set_property PACKAGE_PIN Y19 [get_ports buzzer]
set_property IOSTANDARD LVCMOS33 [get_ports buzzer]