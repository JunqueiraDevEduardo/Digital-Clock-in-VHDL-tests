## =============================================================================
## Digilent Nexys 4 DDR (Artix-7 XC7A100T-1CSG324C) Constraints File
## Top-level entity: digital_clock_top (src/digital_clock_top.vhd)
##
## Pinout verified against Digilent Nexys-4-DDR-Master.xdc (Rev. C).
## Add this file to Vivado Constraints (`constrs_1`) before Implementation
## and Generate Bitstream.
## =============================================================================

## Configuration Bank Voltage Select (eliminates Vivado DRC CFGBVS-1 warning)
set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]

## 100 MHz On-Board Oscillator Clock (Bank 35 MRCC)
set_property -dict { PACKAGE_PIN E3    IOSTANDARD LVCMOS33 } [get_ports { clk }]; #IO_L12P_T1_MRCC_35 Sch=clk100mhz
create_clock -add -name sys_clk_pin -period 10.00 -waveform {0 5} [get_ports { clk }];

## Pushbuttons (All Active-High on Nexys 4 DDR)
##   rst      -> BTNC (N17) : Reset clock to 12:00:00 AM
##   btn_ampm -> BTNR (M17) : Toggle AM <-> PM
##   btn_hour -> BTNU (M18) : Adjust Hours (+1, wraps 12 -> 01)
##   btn_min  -> BTNL (P17) : Adjust Minutes (+1, wraps 59 -> 00)
## NOTE: Do NOT map active-high `rst` directly to red CPU_RESETN (pin C12),
##       because CPU_RESETN on Nexys 4 DDR is active-LOW ('1' at rest).
set_property -dict { PACKAGE_PIN N17   IOSTANDARD LVCMOS33 } [get_ports { rst }];      #IO_L9P_T1_DQS_14 Sch=btnc
set_property -dict { PACKAGE_PIN M17   IOSTANDARD LVCMOS33 } [get_ports { btn_ampm }]; #IO_L10N_T1_D15_14 Sch=btnr
set_property -dict { PACKAGE_PIN M18   IOSTANDARD LVCMOS33 } [get_ports { btn_hour }]; #IO_L4N_T0_D05_14 Sch=btnu
set_property -dict { PACKAGE_PIN P17   IOSTANDARD LVCMOS33 } [get_ports { btn_min }];  #IO_L12P_T1_MRCC_14 Sch=btnl

## 7-Segment Display Cathodes (Active-Low: seg(6 downto 0) = CG..CA)
set_property -dict { PACKAGE_PIN T10   IOSTANDARD LVCMOS33 } [get_ports { seg[0] }]; #IO_L24N_T3_A00_D16_14 Sch=ca
set_property -dict { PACKAGE_PIN R10   IOSTANDARD LVCMOS33 } [get_ports { seg[1] }]; #IO_25_14 Sch=cb
set_property -dict { PACKAGE_PIN K16   IOSTANDARD LVCMOS33 } [get_ports { seg[2] }]; #IO_25_15 Sch=cc
set_property -dict { PACKAGE_PIN K13   IOSTANDARD LVCMOS33 } [get_ports { seg[3] }]; #IO_L17P_T2_A26_15 Sch=cd
set_property -dict { PACKAGE_PIN P15   IOSTANDARD LVCMOS33 } [get_ports { seg[4] }]; #IO_L13P_T2_MRCC_14 Sch=ce
set_property -dict { PACKAGE_PIN T11   IOSTANDARD LVCMOS33 } [get_ports { seg[5] }]; #IO_L19P_T3_A10_D26_14 Sch=cf
set_property -dict { PACKAGE_PIN L18   IOSTANDARD LVCMOS33 } [get_ports { seg[6] }]; #IO_L4P_T0_D04_14 Sch=cg

## 7-Segment Display Decimal Point (Active-Low: lit on AN[4] and AN[2] -> HH.MM.SS)
set_property -dict { PACKAGE_PIN H15   IOSTANDARD LVCMOS33 } [get_ports { dp }]; #IO_L19N_T3_A21_VREF_15 Sch=dp

## 7-Segment Display Anodes (Active-Low: AN[7] leftmost .. AN[0] rightmost)
##   an[7], an[6] : 'A'/'P' and 'M' (AM or PM indicator)
##   an[5], an[4] : Hours   (tens, units + dp -> HH.)
##   an[3], an[2] : Minutes (tens, units + dp -> MM.)
##   an[1], an[0] : Seconds (tens, units)
set_property -dict { PACKAGE_PIN J17   IOSTANDARD LVCMOS33 } [get_ports { an[0] }]; #IO_L23P_T3_FOE_B_15 Sch=an[0]
set_property -dict { PACKAGE_PIN J18   IOSTANDARD LVCMOS33 } [get_ports { an[1] }]; #IO_L23N_T3_FWE_B_15 Sch=an[1]
set_property -dict { PACKAGE_PIN T9    IOSTANDARD LVCMOS33 } [get_ports { an[2] }]; #IO_L24P_T3_A01_D17_14 Sch=an[2]
set_property -dict { PACKAGE_PIN J14   IOSTANDARD LVCMOS33 } [get_ports { an[3] }]; #IO_L19P_T3_A22_15 Sch=an[3]
set_property -dict { PACKAGE_PIN P14   IOSTANDARD LVCMOS33 } [get_ports { an[4] }]; #IO_L8N_T1_D12_14 Sch=an[4]
set_property -dict { PACKAGE_PIN T14   IOSTANDARD LVCMOS33 } [get_ports { an[5] }]; #IO_L14P_T2_SRCC_14 Sch=an[5]
set_property -dict { PACKAGE_PIN K2    IOSTANDARD LVCMOS33 } [get_ports { an[6] }]; #IO_L23P_T3_35 Sch=an[6]
set_property -dict { PACKAGE_PIN U13   IOSTANDARD LVCMOS33 } [get_ports { an[7] }]; #IO_L23N_T3_A02_D18_14 Sch=an[7]
