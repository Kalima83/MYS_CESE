----------------------------------------------------------------------------------
-- Archivo: pwm_axi_ip_tb.vhd (Testbench AXI4-Lite Auto-Verificable)
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity pwm_axi_ip_tb is
end pwm_axi_ip_tb;

architecture Behavioral of pwm_axi_ip_tb is

    constant CLK_PERIOD : time := 10 ns; -- 100 MHz
    constant TOLERANCE  : time := 20 ns; -- Tolerancia +/- 2 ciclos

    signal aclk    : std_logic := '0';
    signal aresetn : std_logic := '0';
    signal pwm_out : std_logic;

    -- Canales de escritura AXI4-Lite
    signal awaddr  : std_logic_vector(3 downto 0)  := (others => '0');
    signal awprot  : std_logic_vector(2 downto 0)  := (others => '0');
    signal awvalid : std_logic                     := '0';
    signal awready : std_logic;
    signal wdata   : std_logic_vector(31 downto 0) := (others => '0');
    signal wstrb   : std_logic_vector(3 downto 0)  := "1111";
    signal wvalid  : std_logic                     := '0';
    signal wready  : std_logic;
    signal bresp   : std_logic_vector(1 downto 0);
    signal bvalid  : std_logic;
    signal bready  : std_logic                     := '0';

    -- Canales de lectura AXI4-Lite
    signal araddr  : std_logic_vector(3 downto 0)  := (others => '0');
    signal arprot  : std_logic_vector(2 downto 0)  := (others => '0');
    signal arvalid : std_logic                     := '0';
    signal arready : std_logic;
    signal rdata   : std_logic_vector(31 downto 0);
    signal rresp   : std_logic_vector(1 downto 0);
    signal rvalid  : std_logic;
    signal rready  : std_logic                     := '0';

begin

    UUT : entity work.pwm_axi_ip_v1_0_S00_AXI
        generic map (
            C_S_AXI_DATA_WIDTH => 32,
            C_S_AXI_ADDR_WIDTH => 4
        )
        port map (
            pwm_out       => pwm_out,
            S_AXI_ACLK    => aclk,
            S_AXI_ARESETN => aresetn,
            S_AXI_AWADDR  => awaddr,
            S_AXI_AWPROT  => awprot,
            S_AXI_AWVALID => awvalid,
            S_AXI_AWREADY => awready,
            S_AXI_WDATA   => wdata,
            S_AXI_WSTRB   => wstrb,
            S_AXI_WVALID  => wvalid,
            S_AXI_WREADY  => wready,
            S_AXI_BRESP   => bresp,
            S_AXI_BVALID  => bvalid,
            S_AXI_BREADY  => bready,
            S_AXI_ARADDR  => araddr,
            S_AXI_ARPROT  => arprot,
            S_AXI_ARVALID => arvalid,
            S_AXI_ARREADY => arready,
            S_AXI_RDATA   => rdata,
            S_AXI_RRESP   => rresp,
            S_AXI_RVALID  => rvalid,
            S_AXI_RREADY  => rready
        );

    aclk <= not aclk after CLK_PERIOD / 2;

    stim_proc : process
        procedure axi_write(addr : in std_logic_vector(3 downto 0); data : in integer) is
        begin
            wait until rising_edge(aclk);
            awaddr  <= addr;
            awvalid <= '1';
            wdata   <= std_logic_vector(to_unsigned(data, 32));
            wvalid  <= '1';
            bready  <= '1';

            wait until (awready = '1' and wready = '1');
            wait until rising_edge(aclk);
            awvalid <= '0';
            wvalid  <= '0';

            wait until bvalid = '1';
            assert (bresp = "00")
                report "[AXI WRITE] FALLO: BRESP distinto de OKAY (00)"
                severity error;

            wait until rising_edge(aclk);
            bready  <= '0';
        end procedure;

        procedure check_pwm_cycle(
            constant expected_ton    : in time;
            constant expected_period : in time;
            constant test_name       : in string
        ) is
            variable t_rise1, t_fall, t_rise2 : time;
            variable measured_ton, measured_period : time;
        begin
            wait until rising_edge(pwm_out);
            wait until rising_edge(pwm_out);
            t_rise1 := now;

            wait until falling_edge(pwm_out);
            t_fall := now;

            wait until rising_edge(pwm_out);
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
        -- Reset activo bajo (50 ns)
        aresetn <= '0';
        wait for 50 ns;
        assert (pwm_out = '0')
            report "[AXI RESET] FALLO: pwm_out activo durante aresetn = '0'"
            severity error;

        aresetn <= '1';
        wait for 50 ns;

        -- 1) Escribir slv_reg0 (0x0) = 2 (~20 kHz, N=19 -> T=48.64 us) y slv_reg1 (0x4) = 64 (25% -> t_ON=12.16 us)
        axi_write(x"0", 2);
        axi_write(x"4", 64);
        check_pwm_cycle(12.16 us, 48.64 us, "AXI Test 1: 20kHz / 25%");
        wait for 50 us;

        -- 2) Cambiar slv_reg1 (0x4) = 192 (75% -> t_ON=36.48 us) manteniendo ~20 kHz
        axi_write(x"4", 192);
        check_pwm_cycle(36.48 us, 48.64 us, "AXI Test 2: 20kHz / 75%");
        wait for 50 us;

        report "=== SIMULACION pwm_axi_ip_tb FINALIZADA SIN ERRORES ===" severity note;
        wait;
    end process;

end Behavioral;