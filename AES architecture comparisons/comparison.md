# 1. First / Original architecture:

Timing:
- The maximal clock frequency achieved without any failing endpoints was 185.85 MHz or a period of 5.4 ns
- The WNS or worst negative slack was 0.103 ns, which would put the actual minimal period at around 5.3 ns
- The WHS or worst hold slack wass 0.204 ns

Power:
- The total on-chip power was 0.156W (core = 0.088W, aes_round = 0.042W, key_expanion = 0.019W and leaf_cells = 0.026W)

Utilization report:
- The total number of slice LUT's as logic are 1320
- The total number of slice registers as FFs are 329
- The total number of F7 MUXes are 320
- The total number of F8 MUXes are 153

# 2. Fully unrolled architecture:

Timing:
- The maximal clock frequency achieved without any failing endpoints was 20 MHz or a period of 50 ns, the reason for such a abysmal Fmax is the extremely long critical path. Eventhough it only takes 2 cycles it is stil slower than the original architecture (64.8ns vs 100ns)
- The WNS or worst negative slack was 0.852 ns
- The WHS or worst hold slack wass 0.260 ns

Power:
- The total on-chip power was 0.609W

Utilization report:
- The total number of slice LUT's as logic are 9448
- The total number of slice registers as FFs are 386
- The total number of F7 MUXes are 3032
- The total number of F8 MUXes are 1034

# 3. 32-bit architecture:

Timing:
- The maximal clock frequency achieved without any failing endpoints was +- 222 MHz or a period of 4.51 ns. This takes a total of 42 cycles to complete, so it is the slowest out of all the architectures.
- The WNS or worst negative slack was 0.015 ns
- The WHS or worst hold slack wass 0.133 ns

Power:
- The total on-chip power was 0.078W

Utilization report:
- The total number of slice LUT's as logic are 674
- The total number of slice registers as FFs are 404
- The total number of F7 MUXes are 128
- The total number of F8 MUXes are 40

# 4. Throughput

To calculate the throughput, we use the following formulas:

```math
\text{Throughput}\ [\text{Mb/s}] = \frac{128\ \text{bit} \times f_{max}\ [\text{MHz}]}{N_{cycles}}
```

with

```math
f_{max}\ [\text{MHz}] = \frac{1000}{T_{clk}\ [\text{ns}] - \text{WNS}\ [\text{ns}]}
```

- **Iterative:** The total throughput of this architecture is 2013,7 Mb/s.
- **Unrolled:** The total throughput of this architecture is 1302,7 Mb/s.
- **32-bit architecture:** The total throughput of this architecture is 678 Mb/s.


# 5. Conclusion for the core
Seeing as at the moment it is unknown how much area the Lighthouse module needs. The best choice or the one using the least amount of area is the 32-bit architecture.

# 6. AES-CTR
Using the 32-bit core, AES-CTR has the following usage-rates, timing & power:

Timing:
- The maximal clock frequency achieved without any failing endpoints was +- 162.6 MHz or a period of 6.15 ns.
- The WNS or worst negative slack was 0.068 ns
- The WHS or worst hold slack wass 0.098 ns

Power:
- The total on-chip power was 0.098W

Utilization report:
- The total number of slice LUT's as logic are 894
- The total number of slice registers as FFs are 926
- The total number of F7 MUXes are 128
- The total number of F8 MUXes are 40

# 7. AES-CMAC
Using the 32-bit core, AES-CMAC has the following usage-rates, timing & power:

Timing:
- The maximal clock frequency achieved without any failing endpoints was +- 194 MHz or a period of 5.15 ns.
- The WNS or worst negative slack was 0.052 ns
- The WHS or worst hold slack wass 0.147 ns

Power:
- The total on-chip power was 0.101W

Utilization report:
- The total number of slice LUT's as logic are 1054
- The total number of slice registers as FFs are 955
- The total number of F7 MUXes are 128
- The total number of F8 MUXes are 40