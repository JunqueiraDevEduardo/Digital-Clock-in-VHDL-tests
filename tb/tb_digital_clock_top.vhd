--------------------------------------------------------------------------------
-- Testbench: tb_digital_clock_top
-- Description:
--   Vivado XSim-friendly classic VHDL-93 self-checking testbench for
--   digital_clock_top (12-hour AM/PM clock with HH.MM.SS decimal points and
--   debounced BTNR/BTNU/BTNL adjustments):
--     - Verifies reset blanks all 8 digits (an = "11111111", seg = "1111111", dp = '1')
--     - Verifies initial display AM 12.00.00 with decimal points ONLY on AN[4] & AN[2]
--     - Verifies BTNR (btn_ampm) switches AN[7:6] from AM -> PM (PM 12.00.00)
--     - Verifies BTNU (btn_hour) adjusts hours 12 -> 01 (PM 01.00.00)
--     - Verifies BTNL (btn_min) adjusts minutes 00 -> 01 (PM 01.01.00)
--     - Verifies 1-second tick advances display to PM 01.01.01
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity tb_digital_clock_top is
end entity tb_digital_clock_top;

architecture sim of tb_digital_clock_top is
    constant CLK_PERIOD   : time     := 10 ns; -- 100 MHz clock
    -- Scaled generics for fast Behavioral Simulation:
    --   1 simulated second  = 160 clock cycles
    --   1 digit scan step   = 4 clock cycles (32 cycles per full 8-digit scan)
    --   button debounce     = 3 clock cycles
    constant SIM_CLK_HZ   : positive := 160;
    constant SIM_SCAN_HZ  : positive := 40;
    constant SIM_DEBOUNCE : positive := 3;

    -- Active-low 7-segment codes (gfedcba)
    constant SEG_0     : std_logic_vector(6 downto 0) := "1000000";
    constant SEG_1     : std_logic_vector(6 downto 0) := "1111001";
    constant SEG_2     : std_logic_vector(6 downto 0) := "0100100";
    constant SEG_A     : std_logic_vector(6 downto 0) := "0001000";
    constant SEG_P     : std_logic_vector(6 downto 0) := "0001100";
    constant SEG_M     : std_logic_vector(6 downto 0) := "1001000";
    constant SEG_BLANK : std_logic_vector(6 downto 0) := "1111111";

    signal clk      : std_logic := '0';
    signal rst      : std_logic := '1';
    signal btn_ampm : std_logic := '0';
    signal btn_hour : std_logic := '0';
    signal btn_min  : std_logic := '0';
    signal seg      : std_logic_vector(6 downto 0);
    signal dp       : std_logic;
    signal an       : std_logic_vector(7 downto 0);
    signal sim_done : boolean := false;
begin

    dut : entity work.digital_clock_top
        generic map (
            CLK_FREQ_HZ     => SIM_CLK_HZ,
            DISP_SCAN_HZ    => SIM_SCAN_HZ,
            DEBOUNCE_CYCLES => SIM_DEBOUNCE
        )
        port map (
            clk      => clk,
            rst      => rst,
            btn_ampm => btn_ampm,
            btn_hour => btn_hour,
            btn_min  => btn_min,
            seg      => seg,
            dp       => dp,
            an       => an
        );

    -- Classic 100 MHz clock generator process
    clk_process : process
    begin
        while not sim_done loop
            clk <= '0';
            wait for CLK_PERIOD / 2;
            clk <= '1';
            wait for CLK_PERIOD / 2;
        end loop;
        wait;
    end process clk_process;

    -- Flat self-checking stimulus process (no nested subprograms)
    stim_proc : process
        variable seen : std_logic_vector(7 downto 0);
    begin
        -- 1. Hold reset (4 cycles) and verify display blanking
        rst      <= '1';
        btn_ampm <= '0';
        btn_hour <= '0';
        btn_min  <= '0';
        for i in 1 to 4 loop
            wait until rising_edge(clk);
        end loop;
        wait for 1 ns;

        assert an = "11111111" and seg = SEG_BLANK and dp = '1'
            report "FAIL: Display outputs not blanked during reset"
            severity failure;

        -- 2. Release reset (3 cycles: 2-FF sync + 1 display pipeline cycle)
        rst <= '0';
        for i in 1 to 3 loop
            wait until rising_edge(clk);
        end loop;

        -- 3. Verify initial display: AM 12.00.00 across 1 full 8-digit scan (32 cycles)
        seen := (others => '0');
        for cyc in 1 to 32 loop
            wait until rising_edge(clk);
            wait for 1 ns;
            case an is
                when "11111110" => seen(0) := '1'; assert seg = SEG_0 and dp = '1' report "FAIL AM 12.00.00 an(0)" severity failure;
                when "11111101" => seen(1) := '1'; assert seg = SEG_0 and dp = '1' report "FAIL AM 12.00.00 an(1)" severity failure;
                when "11111011" => seen(2) := '1'; assert seg = SEG_0 and dp = '0' report "FAIL AM 12.00.00 an(2) dp" severity failure;
                when "11110111" => seen(3) := '1'; assert seg = SEG_0 and dp = '1' report "FAIL AM 12.00.00 an(3)" severity failure;
                when "11101111" => seen(4) := '1'; assert seg = SEG_2 and dp = '0' report "FAIL AM 12.00.00 an(4) dp" severity failure;
                when "11011111" => seen(5) := '1'; assert seg = SEG_1 and dp = '1' report "FAIL AM 12.00.00 an(5)" severity failure;
                when "10111111" => seen(6) := '1'; assert seg = SEG_M and dp = '1' report "FAIL AM 12.00.00 an(6) M" severity failure;
                when "01111111" => seen(7) := '1'; assert seg = SEG_A and dp = '1' report "FAIL AM 12.00.00 an(7) A" severity failure;
                when others     => assert false report "FAIL: Invalid anode pattern at AM 12.00.00" severity failure;
            end case;
        end loop;
        assert seen = "11111111" report "FAIL: Not all 8 digits scanned at AM 12.00.00" severity failure;

        -- 4. Press BTNR (btn_ampm) to switch AM -> PM (hold 8 cycles > debounce, release 8 cycles)
        btn_ampm <= '1';
        for i in 1 to 8 loop
            wait until rising_edge(clk);
        end loop;
        btn_ampm <= '0';
        for i in 1 to 8 loop
            wait until rising_edge(clk);
        end loop;

        -- Verify PM 12.00.00
        seen := (others => '0');
        for cyc in 1 to 32 loop
            wait until rising_edge(clk);
            wait for 1 ns;
            case an is
                when "11111110" => seen(0) := '1'; assert seg = SEG_0 and dp = '1' report "FAIL PM 12.00.00 an(0)" severity failure;
                when "11111101" => seen(1) := '1'; assert seg = SEG_0 and dp = '1' report "FAIL PM 12.00.00 an(1)" severity failure;
                when "11111011" => seen(2) := '1'; assert seg = SEG_0 and dp = '0' report "FAIL PM 12.00.00 an(2) dp" severity failure;
                when "11110111" => seen(3) := '1'; assert seg = SEG_0 and dp = '1' report "FAIL PM 12.00.00 an(3)" severity failure;
                when "11101111" => seen(4) := '1'; assert seg = SEG_2 and dp = '0' report "FAIL PM 12.00.00 an(4) dp" severity failure;
                when "11011111" => seen(5) := '1'; assert seg = SEG_1 and dp = '1' report "FAIL PM 12.00.00 an(5)" severity failure;
                when "10111111" => seen(6) := '1'; assert seg = SEG_M and dp = '1' report "FAIL PM 12.00.00 an(6) M" severity failure;
                when "01111111" => seen(7) := '1'; assert seg = SEG_P and dp = '1' report "FAIL PM 12.00.00 an(7) P" severity failure;
                when others     => assert false report "FAIL: Invalid anode pattern at PM 12.00.00" severity failure;
            end case;
        end loop;
        assert seen = "11111111" report "FAIL: Not all 8 digits scanned at PM 12.00.00" severity failure;

        -- 5. Press BTNU (btn_hour) once -> 12 wraps to 01, then BTNL (btn_min) once -> 00 to 01
        btn_hour <= '1';
        for i in 1 to 8 loop
            wait until rising_edge(clk);
        end loop;
        btn_hour <= '0';
        for i in 1 to 8 loop
            wait until rising_edge(clk);
        end loop;

        btn_min <= '1';
        for i in 1 to 8 loop
            wait until rising_edge(clk);
        end loop;
        btn_min <= '0';
        for i in 1 to 8 loop
            wait until rising_edge(clk);
        end loop;

        -- Verify PM 01.01.00 (still before 1st tick_1hz at cycle 160; currently at ~115 cycles)
        seen := (others => '0');
        for cyc in 1 to 32 loop
            wait until rising_edge(clk);
            wait for 1 ns;
            case an is
                when "11111110" => seen(0) := '1'; assert seg = SEG_0 and dp = '1' report "FAIL PM 01.01.00 an(0)" severity failure;
                when "11111101" => seen(1) := '1'; assert seg = SEG_0 and dp = '1' report "FAIL PM 01.01.00 an(1)" severity failure;
                when "11111011" => seen(2) := '1'; assert seg = SEG_1 and dp = '0' report "FAIL PM 01.01.00 an(2) dp" severity failure;
                when "11110111" => seen(3) := '1'; assert seg = SEG_0 and dp = '1' report "FAIL PM 01.01.00 an(3)" severity failure;
                when "11101111" => seen(4) := '1'; assert seg = SEG_1 and dp = '0' report "FAIL PM 01.01.00 an(4) dp" severity failure;
                when "11011111" => seen(5) := '1'; assert seg = SEG_0 and dp = '1' report "FAIL PM 01.01.00 an(5)" severity failure;
                when "10111111" => seen(6) := '1'; assert seg = SEG_M and dp = '1' report "FAIL PM 01.01.00 an(6) M" severity failure;
                when "01111111" => seen(7) := '1'; assert seg = SEG_P and dp = '1' report "FAIL PM 01.01.00 an(7) P" severity failure;
                when others     => assert false report "FAIL: Invalid anode pattern at PM 01.01.00" severity failure;
            end case;
        end loop;
        assert seen = "11111111" report "FAIL: Not all 8 digits scanned at PM 01.01.00" severity failure;

        -- 6. Wait past 1st tick_1hz (cycle 160) and verify PM 01.01.01
        for i in 1 to 25 loop
            wait until rising_edge(clk);
        end loop;

        seen := (others => '0');
        for cyc in 1 to 32 loop
            wait until rising_edge(clk);
            wait for 1 ns;
            case an is
                when "11111110" => seen(0) := '1'; assert seg = SEG_1 and dp = '1' report "FAIL PM 01.01.01 an(0)" severity failure;
                when "11111101" => seen(1) := '1'; assert seg = SEG_0 and dp = '1' report "FAIL PM 01.01.01 an(1)" severity failure;
                when "11111011" => seen(2) := '1'; assert seg = SEG_1 and dp = '0' report "FAIL PM 01.01.01 an(2) dp" severity failure;
                when "11110111" => seen(3) := '1'; assert seg = SEG_0 and dp = '1' report "FAIL PM 01.01.01 an(3)" severity failure;
                when "11101111" => seen(4) := '1'; assert seg = SEG_1 and dp = '0' report "FAIL PM 01.01.01 an(4) dp" severity failure;
                when "11011111" => seen(5) := '1'; assert seg = SEG_0 and dp = '1' report "FAIL PM 01.01.01 an(5)" severity failure;
                when "10111111" => seen(6) := '1'; assert seg = SEG_M and dp = '1' report "FAIL PM 01.01.01 an(6) M" severity failure;
                when "01111111" => seen(7) := '1'; assert seg = SEG_P and dp = '1' report "FAIL PM 01.01.01 an(7) P" severity failure;
                when others     => assert false report "FAIL: Invalid anode pattern at PM 01.01.01" severity failure;
            end case;
        end loop;
        assert seen = "11111111" report "FAIL: Not all 8 digits scanned at PM 01.01.01" severity failure;

        report "PASS: tb_digital_clock_top verified AM/PM display, HH.MM.SS decimal points, BTNR/BTNU/BTNL adjustments, and 1Hz tick!"
            severity note;

        sim_done <= true;
        wait;
    end process stim_proc;

end architecture sim;
