# Integration plan - Crypto & Lighthouse

## Situation
The submodules Crypto & Lighthouse share the same FPGA. They need to both send their respective information via a UART to the Pico 2.

## A more in depth System Level Diagram

![System level diagram of Crypto and Lighthouse on the FPGA](SO&IP.drawio.png "Zoomed in SLD")

All UARTs have a baud rate of 230400 8N1.
The clock, reset and toplevel files are shared. Both Crypto and Lighthouse have their own UART pins to Pico 2.

## Interfaces
Each module has its own pins, the pins are derived from the `ArtyS7.xdc` constraints file.

| Top-level port | Direction | Pin | Owner | Connects to | Format |
| --- | --- | --- | --- | --- | --- |
| `clk_in` | in | R2 | Shared | 100 MHz oscillator | – |
| `reset_in` | in | G15 | Shared | BTN0 (or a Pico pin) | Active high |
| `PD_d[0..3]` | inout | V17, R16, R14, N13 | LH | 4 photodiode sensors | D lines |
| `PD_envelope[0..3]` | inout | R17, T14, L16, L13 | LH | 4 photodiode sensors | E lines |
| `LH_uart_tx_out` | out | U15 | LH | Pico 2 | 230400 8N1, 12-byte streams |
| `SWIPT_uart_rx_out` | in | U18 | Crypto | SWIPT module (isolated) | 230400 8N1, encrypted waypoint |
| `SWIPT_uart_tx_out` | out | U17 | Crypto | SWIPT module (isolated) | 230400 8N1, reserved |
| `CRYPTO_uart_rx_out` | in | P13 | Crypto | Pico 2 | 230400 8N1, commands (reserved) |
| `CRYPTO_uart_tx_out` | out | U16 | Crypto | Pico 2 | 230400 8N1, Crypto byte streams |
| `led[0..3]` | out | H15, E13, F13, E18 | LH | LD5–LD2 | Status |

The table above gives an overview of the different pins that will be used.

## Shared resources
- **Clock & reset:** both the modules use `clk_48m` & `reset_sync` from `ArtyS7Top.sv`.
- **Shared Files:** `ArtyS7Top.sv` and the constraints file `ArtyS7.xdc`, each submodule only changes their own instance block.
- **LEDs:** All four of the board's LEDs are used by the Lighthouse submodule.

## Communication protocols
- **LH => Pico 2:** Lighthouse's 12-byte streams at 230400 baud 8N1.
- **SWIPT => Crypto:** The encrypted waypoint message as a byte stream at 230400 baud 8N1. The layout of this byte stream is unavailable at the moment, this will be known after T2.
- **Crypto => Pico 2:** This follows the same conventions as Lighthouse, 230400 baud 8N1. This means the Pico 2 can parse both byte streams the same way. 

- Seeing as the Pico 2 receives LH & Crypto on two separate UART receivers, there is no need to add identifiers or anything like that. The Pico 2 will need to tell the Raspberry Pi 5 which byte stream is from which module. The Pico 2 does this by tagging each message/byte stream with its source (Crypto or LH).

- There is also no need to wait before sending byte streams seeing as the submodules transmit on separate UART links.

## Sharing a single FPGA board

The resources that are available on the ArtyS7-50 board are the following:
- 32,600 LUTs
- 65,200 Flip-flops
- 16,300 F7 Muxes
- 8,150 F8 Muxes
- 75 Block RAM (36 Kb)
- 120 DSP Slices.

The most area-efficient AES-core (the 32-bit architecture) used only the following resources:
- 674 LUTs         (2.067%)
- 404 Flip-Flops    (0.620%)
- 128 F7 Muxes      (0.785%)
- 40 F8 Muxes       (0.491%)
- 0 Block RAM       (0%)
- 0 DSP slices      (0%)

This core can run on a clock speed of 222 MHz which is well above the 'required' 48 MHz. Something worth pointing out is that these are only the usage numbers for the core and don't include the modes of operation such as CTR or CMAC.

The usage numbers for the CTR and CMAC mode together (using the 32-bit architecture core) are the following:
- 1948 LUTs        (5.975%)
- 1881 Flip-Flops   (2.885%)
- 256 F7 Muxes      (1.571%)
- 80 F8 Muxes       (0.982%)
- 0 Block RAM       (0%)
- 0 DSP slices      (0%)

Another thing to note is that these numbers have only been achieved by adding the usages of the individual modes. A joint synthesis can result in slightly different numbers.

The Lighthouse module uses:
- 1744 LUTs        (5.350%)
- 241 Flip-Flops    (0.370%)
- TBD F7 Muxes      (TBD%)
- TBD F8 Muxes      (TBD%)
- 4 Block RAM       (5.333%)
- 0 DSP slices      (0%)

So the total usage numbers are for the time being the following:
- 3692 LUTs        (11.325%)
- 2122 Flip-Flops   (3.255%)
- 256 F7 Muxes      (1.571%)
- 80 F8 Muxes       (0.982%)
- 4 Block RAM       (5.333%)
- 0 DSP slices      (0%)

Conclusion:
The totals for all the resources are well below the maximum which means we're definitely off to a good start. Something worth mentioning is that these are only an estimate and not a final result due to the following reasons:

- **Summed:** For crypto the sum of the separately synthesised modes has been used, whilst each mode has its own core. This means that the core is counted twice. Sharing one core would save 674 LUTs & 404 flip-flops.
- **Incomplete:** These are the numbers for an incomplete crypto module, AES-CCM has not yet been implemented.
- **Missing:** The amount of F7 & F8 Muxes that the Lighthouse module uses is not known, the amount of Muxes used by Crypto is extremely low so this should not cause any trouble/problems.