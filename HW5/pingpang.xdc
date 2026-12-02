# ==========================================
# EGO-XZ7 Ping Pong Game
# FPGA: XC7Z020-CLG484-1
# ==========================================

# Clock 100 MHz
set_property PACKAGE_PIN Y9 [get_ports clk]
set_property IOSTANDARD LVCMOS33 [get_ports clk]
create_clock -period 10.000 -name sys_clk [get_ports clk]

# Reset - Center Button (BTNC)
set_property PACKAGE_PIN P16 [get_ports rst]
set_property IOSTANDARD LVCMOS33 [get_ports rst]

# Left Button (BTNL)
set_property PACKAGE_PIN N15 [get_ports btn_l]
set_property IOSTANDARD LVCMOS33 [get_ports btn_l]

# Right Button (BTNR)
set_property PACKAGE_PIN R18 [get_ports btn_r]
set_property IOSTANDARD LVCMOS33 [get_ports btn_r]

# LED0
set_property PACKAGE_PIN T22 [get_ports {led_out[0]}]
set_property IOSTANDARD LVCMOS33 [get_ports {led_out[0]}]

# LED1
set_property PACKAGE_PIN T21 [get_ports {led_out[1]}]
set_property IOSTANDARD LVCMOS33 [get_ports {led_out[1]}]

# LED2
set_property PACKAGE_PIN U22 [get_ports {led_out[2]}]
set_property IOSTANDARD LVCMOS33 [get_ports {led_out[2]}]

# LED3
set_property PACKAGE_PIN U21 [get_ports {led_out[3]}]
set_property IOSTANDARD LVCMOS33 [get_ports {led_out[3]}]

# LED4
set_property PACKAGE_PIN V22 [get_ports {led_out[4]}]
set_property IOSTANDARD LVCMOS33 [get_ports {led_out[4]}]

# LED5
set_property PACKAGE_PIN W22 [get_ports {led_out[5]}]
set_property IOSTANDARD LVCMOS33 [get_ports {led_out[5]}]

# LED6
set_property PACKAGE_PIN U19 [get_ports {led_out[6]}]
set_property IOSTANDARD LVCMOS33 [get_ports {led_out[6]}]

# LED7
set_property PACKAGE_PIN U14 [get_ports {led_out[7]}]
set_property IOSTANDARD LVCMOS33 [get_ports {led_out[7]}]
