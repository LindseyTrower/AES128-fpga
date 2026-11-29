# clock constraint
create_clock -period 10.00 [get_ports clk]

# 1. Original core
# Best period was tested as 5.4 ns, under 20.833 ns (48 MHz)

# 2. Unrolled core
# Best period was tested as 50 ns, above 20.833 ns, therefore this design is not viable

# 3. 32-bit core
# Best period was tested as 4.51 ns, under 20.833 ns (48 MHz)