# DE2-115: 50 MHz oscillator on CLOCK_50
create_clock -name CLOCK_50 -period 20.000 [get_ports CLOCK_50]
derive_pll_clocks
derive_clock_uncertainty

# Buttons, switches, LEDs and 7-segment displays are asynchronous / slow
set_false_path -from [get_ports {KEY[*] SW[*]}]
set_false_path -to   [get_ports {LEDR[*] LEDG[*] HEX*}]
