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
- The maximal clock frequency achieved without any failing endpoints was 20 MHz or a period of 50 ns, the reason for such a abysmal Fmax is the
  extremely long critical path. Eventhough it only takes 2 cycles it is stil slower than the original architecture (64.8ns vs 100ns)
- The WNS or worst negative slack was 0.852 ns
- The WHS or worst hold slack wass 0.260 ns

Power:
- The total on-chip power was 0.609W

Utilization report:
- The total number of slice LUT's as logic are 9448
- The total number of slice registers as FFs are 386
- The total number of F7 MUXes are 3032
- The total number of F8 MUXes are 1034