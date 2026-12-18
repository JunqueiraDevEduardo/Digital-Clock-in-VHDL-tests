--------------------------------------------------------------------------------
-- Testbench: tb_digital_clock_top
-- Description:
--   Vivado XSim-friendly, classic VHDL-93 self-checking testbench for
--   digital_clock_top (no nested procedures/functions or VHDL-2008 constructs).
--   Runs on a 100 MHz (10 ns period) single clock with scaled generics so
--   multiple seconds and full 6-digit display scans complete in ~37 us:
--     - Verifies reset blanks display (an = "11111111", seg = "1111111", dp = '1')
--     - Verifies unused Nexys 4 DDR anodes an(7:6) always remain OFF ("11")
--     - Verifies active-low decimal point dp = '0' ONLY on rightmost digit an(0)
--     - Verifies 00:00:00 -> 00:00:01 -> 00:01:00 rollover and mid-run reset
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity tb_digital_clock_top is
end entity tb_digital_clock_top;

architecture sim of tb_digital_clock_top is
    constant CLK_PERIOD  : time     := 10 ns; -- 100 MHz clock
    -- Scaled generics for fast Behavioral Simulation:
    --   1 simulated second = 60 clock cycles (600 ns)
    --   1 digit scan step  = 5 clock cycles  (50 ns; 30 cycles per full 6-digit scan)
    constant SIM_CLK_HZ  : positive := 60;
    constant SIM_SCAN_HZ : positive := 12;

    constant SEG_0     : std_logic_vector(6 downto 0) := "1000000";
    constant SEG_1     : std_logic_vector(6 downto 0) := "1111001";
    constant SEG_BLANK : std_logic_vector(6 downto 0) := "1111111";

    signal clk      : std_logic := '0';
    signal rst      : std_logic := '1';
    signal seg      : std_logic_vector(6 downto 0);
    signal dp       : std_logic;
    signal an       : std_logic_vector(7 downto 0);
    signal sim_done : boolean := false;
begin

    dut : entity work.digital_clock_top
        generic map (
            CLK_FREQ_HZ  => SIM_CLK_HZ,
            DISP_SCAN_HZ => SIM_SCAN_HZ
        )
        port map (
            clk => clk,
            rst => rst,
            seg => seg,
            dp  => dp,
            an  => an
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

    -- Flat stimulus & verification process (no nested subprograms)
    stim_proc : process
        variable seen : std_logic_vector(5 downto 0);
    begin
        -- 1. Hold synchronous reset (4 cycles: 2-FF sync + 1 submodule reset + margin)
        rst <= '1';
        for i in 1 to 4 loop
            wait until rising_edge(clk);
        end loop;
        wait for 1 ns;

        assert an = "11111111" and seg = SEG_BLANK and dp = '1'
            report "FAIL: Display outputs not blanked during reset"
            severity failure;

        -- 2. Release reset and wait 3 clock edges (2-FF sync release + 1 display pipeline cycle)
        rst <= '0';
        for i in 1 to 3 loop
            wait until rising_edge(clk);
        end loop;

        -- 3. Verify 00:00:00 across one full 6-digit scan (30 clock cycles)
        seen := (others => '0');
        for cyc in 1 to 30 loop
            wait until rising_edge(clk);
            wait for 1 ns;

            assert an(7 downto 6) = "11"
                report "FAIL: Unused anodes an(7:6) must stay OFF ('11')"
                severity failure;

            case an is
                when "11111110" =>
                    seen(0) := '1';
                    assert dp = '0' and seg = SEG_0
                        report "FAIL at 00:00:00 on an(0): expected digit 0 with dp ON"
                        severity failure;
                when "11111101" =>
                    seen(1) := '1';
                    assert dp = '1' and seg = SEG_0
                        report "FAIL at 00:00:00 on an(1): expected digit 0 with dp OFF"
                        severity failure;
                when "11111011" =>
                    seen(2) := '1';
                    assert dp = '1' and seg = SEG_0
                        report "FAIL at 00:00:00 on an(2): expected digit 0 with dp OFF"
                        severity failure;
                when "11110111" =>
                    seen(3) := '1';
                    assert dp = '1' and seg = SEG_0
                        report "FAIL at 00:00:00 on an(3): expected digit 0 with dp OFF"
                        severity failure;
                when "11101111" =>
                    seen(4) := '1';
                    assert dp = '1' and seg = SEG_0
                        report "FAIL at 00:00:00 on an(4): expected digit 0 with dp OFF"
                        severity failure;
                when "11011111" =>
                    seen(5) := '1';
                    assert dp = '1' and seg = SEG_0
                        report "FAIL at 00:00:00 on an(5): expected digit 0 with dp OFF"
                        severity failure;
                when others =>
                    assert false
                        report "FAIL: Invalid anode pattern at 00:00:00"
                        severity failure;
            end case;
        end loop;

        assert seen = "111111"
            report "FAIL: Not all 6 digits were scanned at 00:00:00"
            severity failure;

        -- 4. Advance into second 1 (00:00:01) and verify across one full 6-digit scan
        for i in 1 to 32 loop
            wait until rising_edge(clk);
        end loop;

        seen := (others => '0');
        for cyc in 1 to 30 loop
            wait until rising_edge(clk);
            wait for 1 ns;

            assert an(7 downto 6) = "11"
                report "FAIL: Unused anodes an(7:6) must stay OFF ('11')"
                severity failure;

            case an is
                when "11111110" =>
                    seen(0) := '1';
                    assert dp = '0' and seg = SEG_1
                        report "FAIL at 00:00:01 on an(0): expected digit 1 with dp ON"
                        severity failure;
                when "11111101" =>
                    seen(1) := '1';
                    assert dp = '1' and seg = SEG_0
                        report "FAIL at 00:00:01 on an(1): expected digit 0"
                        severity failure;
                when "11111011" =>
                    seen(2) := '1';
                    assert dp = '1' and seg = SEG_0
                        report "FAIL at 00:00:01 on an(2): expected digit 0"
                        severity failure;
                when "11110111" =>
                    seen(3) := '1';
                    assert dp = '1' and seg = SEG_0
                        report "FAIL at 00:00:01 on an(3): expected digit 0"
                        severity failure;
                when "11101111" =>
                    seen(4) := '1';
                    assert dp = '1' and seg = SEG_0
                        report "FAIL at 00:00:01 on an(4): expected digit 0"
                        severity failure;
                when "11011111" =>
                    seen(5) := '1';
                    assert dp = '1' and seg = SEG_0
                        report "FAIL at 00:00:01 on an(5): expected digit 0"
                        severity failure;
                when others =>
                    assert false
                        report "FAIL: Invalid anode pattern at 00:00:01"
                        severity failure;
            end case;
        end loop;

        assert seen = "111111"
            report "FAIL: Not all 6 digits were scanned at 00:00:01"
            severity failure;

        -- 5. Advance to second 60 (00:01:00) -> 58 more full seconds + 30 cycles = 3510 cycles
        for i in 1 to (58 * SIM_CLK_HZ + 30) loop
            wait until rising_edge(clk);
        end loop;

        seen := (others => '0');
        for cyc in 1 to 30 loop
            wait until rising_edge(clk);
            wait for 1 ns;

            assert an(7 downto 6) = "11"
                report "FAIL: Unused anodes an(7:6) must stay OFF ('11')"
                severity failure;

            case an is
                when "11111110" =>
                    seen(0) := '1';
                    assert dp = '0' and seg = SEG_0
                        report "FAIL at 00:01:00 on an(0): expected digit 0 with dp ON"
                        severity failure;
                when "11111101" =>
                    seen(1) := '1';
                    assert dp = '1' and seg = SEG_0
                        report "FAIL at 00:01:00 on an(1): expected digit 0"
                        severity failure;
                when "11111011" =>
                    seen(2) := '1';
                    assert dp = '1' and seg = SEG_1
                        report "FAIL at 00:01:00 on an(2): expected digit 1 (min_units)"
                        severity failure;
                when "11110111" =>
                    seen(3) := '1';
                    assert dp = '1' and seg = SEG_0
                        report "FAIL at 00:01:00 on an(3): expected digit 0"
                        severity failure;
                when "11101111" =>
                    seen(4) := '1';
                    assert dp = '1' and seg = SEG_0
                        report "FAIL at 00:01:00 on an(4): expected digit 0"
                        severity failure;
                when "11011111" =>
                    seen(5) := '1';
                    assert dp = '1' and seg = SEG_0
                        report "FAIL at 00:01:00 on an(5): expected digit 0"
                        severity failure;
                when others =>
                    assert false
                        report "FAIL: Invalid anode pattern at 00:01:00"
                        severity failure;
            end case;
        end loop;

        assert seen = "111111"
            report "FAIL: Not all 6 digits were scanned at 00:01:00"
            severity failure;

        -- 6. Verify mid-run reset blanks all 8 digits (3 cycles: 2-FF sync + 1 submodule reset)
        rst <= '1';
        for i in 1 to 3 loop
            wait until rising_edge(clk);
        end loop;
        wait for 1 ns;

        assert an = "11111111" and seg = SEG_BLANK and dp = '1'
            report "FAIL: Mid-run synchronous reset did not blank display"
            severity failure;

        report "PASS: tb_digital_clock_top verified Nexys 4 DDR 8-digit HH:MM:SS display, last-digit dp, and reset!"
            severity note;

        sim_done <= true;
        wait;
    end process stim_proc;

end architecture sim;
