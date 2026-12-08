## Salida PWM hacia el LED Indicador (LD0 Verde - Pin R14)
set_property -dict { PACKAGE_PIN R14   IOSTANDARD LVCMOS33 } [get_ports { pwm_out_0 }];

## Propiedad global para evitar bloqueos en el Bitstream
set_property BITSTREAM.STARTUP.STARTUPCLK CCLK [current_design];