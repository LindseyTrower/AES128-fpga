## Configuration options, can be used for all designs
set_property BITSTREAM.CONFIG.CONFIGRATE 50 [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property CFGBVS VCCO [current_design]
set_property BITSTREAM.CONFIG.SPI_BUSWIDTH 4 [current_design]
set_property CONFIG_MODE SPIx4 [current_design]

# Maps port 'clk_in' to physical pin R2 (100 MHz System Clock)
set_property -dict { PACKAGE_PIN R2 IOSTANDARD LVCMOS33 } [get_ports { clk_in }];

# Retrieve the core clock from the clock wizard
set CORE_CLK [get_clocks -of_objects [get_pins clock_wiz_inst/clk_out1]]
set_input_delay -clock $CORE_CLK -max 0 [get_ports {PD_d* PD_envelope* reset_in}]
set_input_delay -clock $CORE_CLK -min 0 [get_ports {PD_d* PD_envelope* reset_in}]
set_output_delay -clock $CORE_CLK -max 0 [get_ports {LH_uart_tx_out SWIPT_uart_tx_out CRYPTO_uart_tx_out}]
set_output_delay -clock $CORE_CLK -min 0 [get_ports {LH_uart_tx_out SWIPT_uart_tx_out CRYPTO_uart_tx_out}]

# Maps port 'reset_in' to physical pin G15 (BTN0) / can be mapped to PICO pin
set_property -dict { PACKAGE_PIN G15 IOSTANDARD LVCMOS33 } [get_ports { reset_in }];

set_property -dict { PACKAGE_PIN L13   IOSTANDARD LVCMOS33 } [get_ports { PD_envelope[3] }];   #Sch=ck_io[0]
set_property -dict { PACKAGE_PIN N13   IOSTANDARD LVCMOS33 } [get_ports { PD_d[3] }];          #Sch=ck_io[1]
set_property -dict { PACKAGE_PIN L16   IOSTANDARD LVCMOS33 } [get_ports { PD_envelope[2] }];   #Sch=ck_io[2]
set_property -dict { PACKAGE_PIN R14   IOSTANDARD LVCMOS33 } [get_ports { PD_d[2] }];          #Sch=ck_io[3]
set_property -dict { PACKAGE_PIN T14   IOSTANDARD LVCMOS33 } [get_ports { PD_envelope[1] }];   #Sch=ck_io[4]
set_property -dict { PACKAGE_PIN R16   IOSTANDARD LVCMOS33 } [get_ports { PD_d[1] }];          #Sch=ck_io[5]
set_property -dict { PACKAGE_PIN R17   IOSTANDARD LVCMOS33 } [get_ports { PD_envelope[0] }];   #Sch=ck_io[6]
set_property -dict { PACKAGE_PIN V17   IOSTANDARD LVCMOS33 } [get_ports { PD_d[0] }];          #Sch=ck_io[7]

set_property PULLUP FALSE [get_ports { PD_d[*] }]
set_property PULLDOWN FALSE [get_ports { PD_d[*] }]
set_property PULLUP FALSE [get_ports { PD_envelope[*] }]
set_property PULLDOWN FALSE [get_ports { PD_envelope[*] }]

## LH UART
set_property -dict { PACKAGE_PIN U15 IOSTANDARD LVCMOS33 } [get_ports { LH_uart_tx_out }];

## SWIPT UART
set_property -dict { PACKAGE_PIN U18 IOSTANDARD LVCMOS33 } [get_ports { SWIPT_uart_rx_out }];
set_property -dict { PACKAGE_PIN U17 IOSTANDARD LVCMOS33 } [get_ports { SWIPT_uart_tx_out }];

## CRYPTO UART
set_property -dict { PACKAGE_PIN P13 IOSTANDARD LVCMOS33 } [get_ports { CRYPTO_uart_rx_out }];
set_property -dict { PACKAGE_PIN U16 IOSTANDARD LVCMOS33 } [get_ports { CRYPTO_uart_tx_out }];

#  DEBUG LEDs
set_property -dict { PACKAGE_PIN H15   IOSTANDARD LVCMOS33 } [get_ports { led[0] }]; # LD5
set_property -dict { PACKAGE_PIN E13   IOSTANDARD LVCMOS33 } [get_ports { led[1] }]; # LD4
set_property -dict { PACKAGE_PIN F13   IOSTANDARD LVCMOS33 } [get_ports { led[2] }]; # LD3
set_property -dict { PACKAGE_PIN E18   IOSTANDARD LVCMOS33 } [get_ports { led[3] }]; # LD2

set_property INTERNAL_VREF 0.675 [get_iobanks 34]