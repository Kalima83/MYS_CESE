# Trabajo Final de MyS - CESE 
## Controlador PWM Personalizado (IP Core AXI4-Lite) sobre Xilinx Zynq-7010

Desarrollo de un sistema embebido heterogéneo Hardware/Software (**PS + PL**) implementado sobre la plataforma **Digilent Arty Z7-10** (`xc7z010clg400-1`). El diseño encapsula un generador de Modulación por Ancho de Pulso (PWM) determinista en VHDL dentro de un periférico personalizado **AXI4-Lite**, controlado dinámicamente en tiempo real desde una aplicación *bare-metal* en lenguaje C ejecutada en el procesador **ARM Cortex-A9** mediante consola **CoreSight DCC** sobre JTAG.

> **Contexto Académico:** Trabajo Práctico Final de la asignatura *Microarquitecturas y Softcores* — Maestría en Inteligencia Artificial Embebida (MIAE - FIUBA). Forma parte de la capa de excitación física del Equipo de Prueba Automatizado (EPA) del proyecto *"Diagnóstico para sistemas electrónicos con telemetría de degradación"*.

---

## Arquitectura del Sistema (PS – PL)

El hardware implementado en **Vivado IP Integrator** (`design_1`) interconecta el dominio de procesamiento con la lógica programable a una frecuencia de reloj de fabric $f_{\text{clk}} = 100\text{ MHz}$ ($T_{\text{clk}} = 10\text{ ns}$):

* **`processing_system7_0` (ZYNQ7 Processing System):** Núcleo ARM Cortex-A9 con interfaz maestra `M_AXI_GP0` habilitada, reloj `FCLK_CLK0` ($100\text{ MHz}$) y reset `FCLK_RESET0_N`.
* **`ps7_0_axi_periph` (AXI Interconnect):** Enrutamiento y conversión de transacciones de 32 bits entre el bus maestro AXI3 del PS y la interfaz esclava AXI4-Lite del periférico.
* **`rst_ps7_0_100M` (Processor System Reset):** Sincronización del reset activo en bajo (`peripheral_aresetn`) al dominio de $100\text{ MHz}$.
* **`pwm_axi_ip_0` (IP Core PWM Custom):** Periférico VHDL con envoltorio esclavo AXI4-Lite (`S00_AXI`) y salida física `pwm_out_0` mapeada al pin **`R14`** (`LD0` verde, estándar `LVCMOS33`).

### Microarquitectura del Núcleo `pwm_generator`

El periférico opera de forma completamente síncrona mediante tres etapas encadenadas:
1. **Prescaler Configurable (Generador de Ticks):** Divide $f_{\text{clk}} = 100\text{ MHz}$ según `sel_freq` para generar 256 pasos por período PWM:

| `sel_freq` | Frecuencia Nominal | Frecuencia de Tick | Módulo Divisor Efectivo ($N$) | Período Medido ($T$) | Frecuencia Real |
| :---: | :---: | :---: | :---: | :---: | :---: |
| `0` (`"00"`) | $1\text{ kHz}$ | $256\text{ kHz}$ | $390$ | $998,40\ \mu\text{s}$ | $1001,60\text{ Hz}$ |
| `1` (`"01"`) | $10\text{ kHz}$ | $2,56\text{ MHz}$ | $39$ | $99,84\ \mu\text{s}$ | $10,02\text{ kHz}$ |
| `2` (`"10"`) | $20\text{ kHz}$ | $5,12\text{ MHz}$ | $19$ | $48,64\ \mu\text{s}$ | $20,56\text{ kHz}$ |

2. **Contador de Período (8 bits):** Cuenta libremente de `0` a `255` en cada pulso del prescaler.
3. **Comparador Digital:** Genera `pwm_out = '1'` mientras `count_val < duty_cycle` y `'0'` en caso contrario ($0\text{ a }255$).

---

## Mapa de Memoria AXI4-Lite

El periférico está mapeado a partir de la dirección base **`0x43C00000`** (rango de $64\text{ KB}$, `0x43C00000` – `0x43C0FFFF`):

| Registro | Offset | Dirección Física | Acceso | Bits Activos | Descripción |
| :--- | :---: | :---: | :---: | :---: | :--- |
| `slv_reg0` | `0x00` | `0x43C00000` | R/W | `[1:0]` | Selector discreto de frecuencia (`0`: 1 kHz, `1`: 10 kHz, `2`: 20 kHz). |
| `slv_reg1` | `0x04` | `0x43C00004` | R/W | `[7:0]` | Ciclo de trabajo de 8 bits (`0` = 0 %, `128` = 50 %, `255` $\approx$ 100 %). |
| `slv_reg2` | `0x08` | `0x43C00008` | R/W | `[31:0]` | Registro esclavo auxiliar de propósito general. |
| `slv_reg3` | `0x0C` | `0x43C0000C` | R/W | `[31:0]` | Registro esclavo auxiliar de propósito general. |

---

## Estructura del Repositorio

```text
├── vivado/
│   ├── ip_repo/
│   │   └── pwm_axi_ip_1.0/        # Código fuente VHDL del IP Core (pwm_generator.vhd + wrapper AXI)
│   ├── constraints/
│   │   └── arty_z7_10.xdc         # Asignación física de pin R14 (LD0) y propiedades de bitstream
│   ├── sim/
│   │   ├── pwm_generator_tb.vhd   # Testbench auto-verificable (assert/now) del núcleo PWM
│   │   └── pwm_axi_ip_tb.vhd      # Testbench auto-verificable de transacciones AXI4-Lite
│   └── hw_export/
│       ├── design_1_wrapper.bit   # Bitstream generado para xc7z010clg400-1
│       └── design_1_wrapper.hdf   # Definición de hardware exportada hacia Xilinx SDK
├── sdk/
│   └── pwm_uart_ctrl/
│       └── src/
│           └── main.c             # Aplicación C bare-metal (menú interactivo vía CoreSight DCC)

```

---

## Resultados de Implementación (Post-Implementation)

* **Utilización de Recursos (`xc7z010clg400-1`):**
  * **Sistema completo (`design_1_wrapper`):** 447 Slice LUTs (**2,54 %**), 665 Flip-Flops (**1,89 %**), 0 BRAM, 0 DSP48E1.
  * **Núcleo IP propio (`pwm_axi_ip_0`):** 93 Slice LUTs (**0,53 %**), 196 Flip-Flops (**0,56 %**).
* **Cierre Temporal (*Timing Closure* a $100\text{ MHz}$):**
  * **Worst Negative Slack (WNS):** `+4,281 ns` (0 endpoints con fallos).
  * **Worst Hold Slack (WHS):** `+0,047 ns` (0 endpoints con fallos).
  * **Worst Pulse Width Slack (WPWS):** `+4,020 ns`.

---

## Guía de Simulación y Despliegue

### 1. Simulación Auto-Verificable en Vivado Simulator
1. Abrir el proyecto en **Vivado (v2018.1 o superior)**.
2. En **Simulation Sources -> sim_1**, establecer como *Top* el banco de prueba deseado (`pwm_generator_tb` o `pwm_axi_ip_tb`).
3. Ejecutar **Run Simulation -> Run Behavioral Simulation** (`run 4 ms` para `pwm_generator_tb` o `run 300 us` para `pwm_axi_ip_tb`).
4. Verificar en la **Tcl Console** los reportes automáticos `Note: [Prueba ...] OK -> t_ON = ... | T = ...` con tolerancia de $\pm 20\text{ ns}$.

### 2. Compilación de Firmware en Xilinx SDK
1. Crear un proyecto de aplicación *Empty Application* importando `design_1_wrapper.hdf` y agregar `main.c` en `src/`.
2. En **Board Support Package Settings (`system.mss`) -> standalone**, configurar `stdin` y `stdout` hacia **`ps7_coresight_comp_0`** para habilitar la consola serie sobre JTAG (CoreSight DCC).
3. Compilar el proyecto para generar `pwm_uart_ctrl.elf`.

### 3. Despliegue en Hardware Remoto mediante XSCT
Desde la consola **XSCT** (*Xilinx Software Command-Line Tool*), ejecutar la siguiente secuencia:

```tcl
# 1. Conectar al servidor JTAG remoto y seleccionar el núcleo ARM Cortex-A9
connect -url tcp:lseserver.ddns.net:3121
targets -set -nocase -filter {name =~ "arm*#0"}

# 2. Cargar definición de hardware, programar FPGA e inicializar PS
loadhw design_1_wrapper.hdf
fpga design_1_wrapper.bit
source ps7_init.tcl
ps7_init
ps7_post_config

# 3. Abrir terminal JTAG, descargar binario ELF y ejecutar
jtagterminal -start
dow pwm_uart_ctrl.elf
con
```

### 4. Inspección Directa de Registros AXI en Silicio
Para comprobar la escritura efectiva desde el procesador hacia la lógica programable sin detener la placa físicamente:

```tcl
stop
mrd -force 0x43C00000 2
con
```
*Salida esperada (ejemplo con `sel_freq = 1` y `duty_cycle = 192`):*
```text
43C00000:   00000001
43C00004:   000000C0
```
