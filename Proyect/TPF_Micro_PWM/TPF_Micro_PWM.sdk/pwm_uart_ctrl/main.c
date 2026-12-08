#include "xil_io.h"
#include "xil_printf.h"
#include "xparameters.h"

#define PWM_BASE_ADDR   XPAR_PWM_AXI_IP_0_S00_AXI_BASEADDR
#define REG_SEL_FREQ    0x00  // slv_reg0(1 downto 0)
#define REG_DUTY_CYCLE  0x04  // slv_reg1(7 downto 0)

// Lee un entero positivo desde CoreSight DCC / UART manejando \r y \n
static int leer_entero(void) {
    int val = 0;
    int digitos = 0;
    char c;

    while (1) {
        c = inbyte();
        if (c == '\r' || c == '\n') {
            if (digitos > 0) {
                xil_printf("\r\n");
                return val;
            }
        } else if (c >= '0' && c <= '9') {
            xil_printf("%c", c);  // eco local en JTAG Terminal
            val = val * 10 + (c - '0');
            digitos++;
        }
    }
}

int main(void) {
    int op = 0, val = 0;
    u32 sel_freq = 0, duty = 128;

    Xil_Out32(PWM_BASE_ADDR + REG_SEL_FREQ, sel_freq);
    Xil_Out32(PWM_BASE_ADDR + REG_DUTY_CYCLE, duty);

    xil_printf("\r\n==========================================\r\n");
    xil_printf("  Controlador PWM por AXI4-Lite (JTAG)\r\n");
    xil_printf("  Base Addr: 0x%08X\r\n", PWM_BASE_ADDR);
    xil_printf("==========================================\r\n");

    while (1) {
        xil_printf("\r\n[1] Selector frecuencia (0: 1kHz | 1: 10kHz | 2: 20kHz)\r\n");
        xil_printf("[2] Duty Cycle (0-255)\r\n");
        xil_printf("[3] Leer registros actuales\r\n");
        xil_printf("Opcion > ");

        op = leer_entero();

        if (op == 1) {
            xil_printf("Ingrese sel_freq (0 - 2): ");
            val = leer_entero();
            if (val >= 0 && val <= 2) {
                sel_freq = (u32)val;
                Xil_Out32(PWM_BASE_ADDR + REG_SEL_FREQ, sel_freq);
                xil_printf("OK -> sel_freq = %u\r\n", (unsigned int)sel_freq);
            } else {
                xil_printf("Fuera de rango (use 0, 1 o 2).\r\n");
            }
        }
        else if (op == 2) {
            xil_printf("Ingrese duty_cycle (0 - 255): ");
            val = leer_entero();
            if (val >= 0 && val <= 255) {
                duty = (u32)val;
                Xil_Out32(PWM_BASE_ADDR + REG_DUTY_CYCLE, duty);
                xil_printf("OK -> duty_cycle = %u\r\n", (unsigned int)duty);
            } else {
                xil_printf("Fuera de rango (use 0 a 255).\r\n");
            }
        }
        else if (op == 3) {
            u32 r0 = Xil_In32(PWM_BASE_ADDR + REG_SEL_FREQ);
            u32 r1 = Xil_In32(PWM_BASE_ADDR + REG_DUTY_CYCLE);
            xil_printf("slv_reg0 (sel_freq)   = %u\r\n", (unsigned int)(r0 & 0x3));
            xil_printf("slv_reg1 (duty_cycle) = %u\r\n", (unsigned int)(r1 & 0xFF));
        }
        else {
            xil_printf("Opcion invalida.\r\n");
        }
    }
    return 0;
}
