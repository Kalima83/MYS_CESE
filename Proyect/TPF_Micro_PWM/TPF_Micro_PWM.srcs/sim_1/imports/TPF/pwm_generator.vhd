----------------------------------------------------------------------------------
-- Asignatura: Circuitos Lógicos Programables (CLP)
-- Proyecto: Módulo Generador PWM para Telemetría de Degradación
-- Archivo: pwm_generator.vhd
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity pwm_generator is
    Generic (
        CLK_FREQ_HZ : integer := 125_000_000 -- Reloj de la FPGA  Arty Z7 (125 MHz por defecto)
    );
    Port (
        clk         : in  STD_LOGIC;                    -- Reloj principal del sistema
        rst         : in  STD_LOGIC;                    -- Reset asincrónico activo en alto
        sel_freq    : in  STD_LOGIC_VECTOR (1 downto 0); -- "00": 1kHz, "01": 10kHz, "10": 20kHz
        duty_cycle  : in  STD_LOGIC_VECTOR (7 downto 0); -- Resolución de 8 bits (0-255)
        pwm_out     : out STD_LOGIC                     -- Salida de conmutación PWM
    );
end pwm_generator;

architecture Behavioral of pwm_generator is

    -- Registro contador para el prescaler
    signal prescaler_cnt : integer range 0 to 100_000 := 0;
    signal prescaler_max : integer range 0 to 100_000 := 488; 
    signal tick_en       : std_logic := '0';

    -- Contador de período PWM (0 a 255)
    signal pwm_cnt       : unsigned(7 downto 0) := (others => '0');

begin

    -- 1. Selección del valor límite del prescaler según sel_freq
        -- Cálculo: Prescaler_Max = CLK_FREQ_HZ / (f_pwm * 256)
        -- límite del prescaler para 125 MHz:
        -- f_pwm = 1  kHz -> N = 125MHz / (1kHz  * 256) = 488.28 -> 488
        -- f_pwm = 10 kHz -> N = 125MHz / (10kHz * 256) = 48.82  -> 49
        -- f_pwm = 20 kHz -> N = 125MHz / (20kHz * 256) = 24.41  -> 24
   
    process(sel_freq)
    begin
        case sel_freq is
            when "00" => 
                -- f_pwm = 1 kHz -> f_tick = 256 kHz -> 125MHz / 256kHz = 488.28
                prescaler_max <= CLK_FREQ_HZ / (1000 * 256);
            when "01" => 
                -- f_pwm = 10 kHz -> f_tick = 2.56 MHz -> 125MHz / 2.56MHz = 48.82
                prescaler_max <= CLK_FREQ_HZ / (10_000 * 256);
            when "10" => 
                -- f_pwm = 20 kHz -> f_tick = 5.12 MHz -> 125MHz / 5.12MHz = 24.41
                prescaler_max <= CLK_FREQ_HZ / (20_000 * 256);
            when others => 
                prescaler_max <= CLK_FREQ_HZ / (1000 * 256);
        end case;
    end process;

    -- 2. Divisor de frecuencia (Generador de Ticks)
    process(clk, rst)
    begin
        if rst = '1' then
            prescaler_cnt <= 0; -- El contador del prescaler se fuerza inmediatamente a 0
            tick_en       <= '0'; -- Deshabilita cualquier generación de tick
        elsif rising_edge(clk) then
            if prescaler_cnt >= (prescaler_max - 1) then
                prescaler_cnt <= 0;
                tick_en       <= '1'; -- Pulso de habilitación de 1 ciclo de reloj
            else
                prescaler_cnt <= prescaler_cnt + 1;
                tick_en       <= '0';
            end if;
        end if;
    end process;

    -- 3. Contador de período PWM (0 a 255)
    process(clk, rst)
    begin
        if rst = '1' then
            pwm_cnt <= (others => '0'); -- El contador de período PWM se fuerza inmediatamente a 0
        elsif rising_edge(clk) then
            if tick_en = '1' then
                pwm_cnt <= pwm_cnt + 1; -- Incrementa el contador de período PWM
            end if;
        end if;
    end process;

    -- 4. Comparador Digital para la generación de pwm_out
    process(clk, rst)
    begin
        if rst = '1' then
            pwm_out <= '0';
        elsif rising_edge(clk) then
            if pwm_cnt < unsigned(duty_cycle) then
                pwm_out <= '1';
            else
                pwm_out <= '0'; -- Fuerza a 0. Apaga el transistor de potencia mientras el sistema esté reseteado
            end if;
        end if;
    end process;

end Behavioral;
