# 185 MHz clock constraint
create_clock -period 5.400 [get_ports clk]

# WNS of 0.103 ns and WHS of 0.204 ns so the maximal clock is somewhere in th erange of
# 185 to 190 MHz which is well above the 48 MHz of the board (only the core has been tested so far)