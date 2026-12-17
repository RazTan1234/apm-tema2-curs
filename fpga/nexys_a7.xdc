## Nexys A7-100T - automat de bauturi (Coca-Cola)
## Pinii sunt luati din Nexys-A7-100T-Master.xdc (Digilent), verificati unul cate unul.

## Ceas 100MHz
set_property -dict { PACKAGE_PIN E3    IOSTANDARD LVCMOS33 } [get_ports { CLK100MHZ }];
create_clock -add -name sys_clk_pin -period 10.00 -waveform {0 5} [get_ports { CLK100MHZ }];

## Switch-uri (sus = 1): SW[0] = B1, moneda de 5 lei; SW[1] = B2, moneda de 10 lei
set_property -dict { PACKAGE_PIN J15   IOSTANDARD LVCMOS33 } [get_ports { SW[0] }];
set_property -dict { PACKAGE_PIN L16   IOSTANDARD LVCMOS33 } [get_ports { SW[1] }];

## Butonul din mijloc: BTNC = reset (apasat = 1)
set_property -dict { PACKAGE_PIN N17   IOSTANDARD LVCMOS33 } [get_ports { BTNC }];

## LED-uri: LED[0] = ESB (cola), LED[1] = EB1 (rest 2 lei), LED[2] = EB2 (rest 7 lei)
set_property -dict { PACKAGE_PIN H17   IOSTANDARD LVCMOS33 } [get_ports { LED[0] }];
set_property -dict { PACKAGE_PIN K15   IOSTANDARD LVCMOS33 } [get_ports { LED[1] }];
set_property -dict { PACKAGE_PIN J13   IOSTANDARD LVCMOS33 } [get_ports { LED[2] }];
