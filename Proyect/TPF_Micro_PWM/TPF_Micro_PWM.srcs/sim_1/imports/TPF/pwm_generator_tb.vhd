----------------------------------------------------------------------------------
-- Archivo: pwm_generator_tb.vhd (Testbench Auto-Verificable para Vivado)
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity pwm_generator_tb is
end pwm_generator_tb;

architecture Behavior of pwm_generator_tb is

    constant CLK_PERIOD : time := 10 ns; -- Reloj de 100 MHz
    constant TOLERANCE  : time := 20 ns; -- Tolerancia de +/- 2 ciclos de reloj

    signal tb_clk        : std_logic := '0';
    signal tb_rst        : std_logic := '0';
    signal tb_sel_freq   : std_logic_vector(1 downto 0) := "00";
    signal tb_duty_cycle : std_logic_vector(7 downto 0) := x"00";
    signal tb_pwm_out    : std_logic;

begin

    UUT: entity work.pwm_generator
        generic map (
            CLK_FREQ_HZ => 100_000_000
        )
        port map (
            clk        => tb_clk,
            rst        => tb_rst,
            sel_freq   => tb_sel_freq,
            duty_cycle => tb_duty_cycle,
            pwm_out    => tb_pwm_out
        );

    -- Generador de Reloj (100 MHz)
    clk_process : process
    begin
        tb_clk <= '0';
        wait for CLK_PERIOD/2;
        tb_clk <= '1';
        wait for CLK_PERIOD/2;
    end process;

    -- Proceso de Estímulos y Auto-Verificación Temporal
    stim_proc: process
        -- Procedimiento auxiliar para medir y verificar t_ON y Período T automáticamente
        procedure check_pwm_cycle(
            constant expected_ton    : in time;
            constant expected_period : in time;
            constant test_name       : in string
        ) is
            variable t_rise1, t_fall, t_rise2 : time;
            variable measured_ton, measured_period : time;
        begin
            -- Sincronizar con un ciclo completo limpio (descarta ciclo de transición)
            wait until rising_edge(tb_pwm_out);
            wait until rising_edge(tb_pwm_out);
            t_rise1 := now;

            wait until falling_edge(tb_pwm_out);
            t_fall := now;

            wait until rising_edge(tb_pwm_out);
            t_rise2 := now;

            measured_ton    := t_fall - t_rise1;
            measured_period := t_rise2 - t_rise1;

            assert (abs(measured_ton - expected_ton) <= TOLERANCE)
                report "[" & test_name & "] FALLO en t_ON: esperado " &
                       time'image(expected_ton) & ", medido " & time'image(measured_ton)
                severity error;

            assert (abs(measured_period - expected_period) <= TOLERANCE)
                report "[" & test_name & "] FALLO en Periodo T: esperado " &
                       time'image(expected_period) & ", medido " & time'image(measured_period)
                severity error;

            report "[" & test_name & "] OK -> t_ON = " & time'image(measured_ton) &
                   " | T = " & time'image(measured_period)
                severity note;
        end procedure;

    begin
        -- 1. Aplicar Reset y verificar estado inicial
        tb_rst <= '1';
        wait for 100 ns;
        assert (tb_pwm_out = '0')
            report "[RESET] FALLO: pwm_out no se inicializo en '0' durante reset."
            severity error;

        tb_rst <= '0';
        wait for 100 ns;

        -- 2. Prueba 1: Frecuencia ~20 kHz ("10"), Duty Cycle = 25% (64/256)
        -- N=19 ciclos -> T = 48.64 us (20.56 kHz), t_ON = 12.16 us
        tb_sel_freq   <= "10";
        tb_duty_cycle <= std_logic_vector(to_unsigned(64, 8));
        check_pwm_cycle(12.16 us, 48.64 us, "Prueba 1: 20kHz / 25%");
        wait for 50 us;

        -- 3. Prueba 2: Frecuencia ~20 kHz ("10"), Duty Cycle = 50% (128/256)
        -- N=19 ciclos -> T = 48.64 us (20.56 kHz), t_ON = 24.32 us
        tb_duty_cycle <= std_logic_vector(to_unsigned(128, 8));
        check_pwm_cycle(24.32 us, 48.64 us, "Prueba 2: 20kHz / 50%");
        wait for 50 us;

        -- 4. Prueba 3: Frecuencia ~10 kHz ("01"), Duty Cycle = 75% (192/256)
        -- N=39 ciclos -> T = 99.84 us (10.02 kHz), t_ON = 74.88 us
        tb_sel_freq   <= "01";
        tb_duty_cycle <= std_logic_vector(to_unsigned(192, 8));
        check_pwm_cycle(74.88 us, 99.84 us, "Prueba 3: 10kHz / 75%");
        wait for 100 us;

        -- 5. Prueba 4: Frecuencia ~1 kHz ("00"), Duty Cycle = 50% (128/256)
        -- N=390 ciclos -> T = 998.40 us (1001.60 Hz), t_ON = 499.20 us
        tb_sel_freq   <= "00";
        tb_duty_cycle <= std_logic_vector(to_unsigned(128, 8));
        check_pwm_cycle(499.20 us, 998.40 us, "Prueba 4: 1kHz / 50%");
        wait for 500 us;

        report "=== SIMULACION pwm_generator_tb FINALIZADA SIN ERRORES ===" severity note;
        wait;
    end process;

end Behavior;