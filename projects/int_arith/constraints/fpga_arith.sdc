# fpga_arith_top: 50 MHz board clock, system clock = CLOCK_50 / 2 (flip-flop clk_div)
create_clock -name CLOCK_50 -period 20.000 [get_ports CLOCK_50]
create_generated_clock -name clk_sys -source [get_ports CLOCK_50] -divide_by 2 [get_registers clk_div]

# JTAG clock of the USB-Blaster (virtual JTAG link), unrelated to the system clock:
# the link crosses with a toggle synchronizer, see rtl/fpga/jtag_link.v
create_clock -name altera_reserved_tck -period 100.000 [get_ports altera_reserved_tck]
set_clock_groups -asynchronous -group [get_clocks altera_reserved_tck] -group [get_clocks {CLOCK_50 clk_sys}]
derive_clock_uncertainty

# Buttons, LEDs and 7-segment displays are asynchronous / slow
set_false_path -from [get_ports {KEY[*]}]
set_false_path -to   [get_ports {LEDR[*] LEDG[*] HEX*}]
