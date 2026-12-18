--------------------------------------------------------------------------------
-- Testbench: tb_time_counter
-- Description:
--   Self-checking classic VHDL-93 testbench verifying the synchronous 12-hour
--   AM/PM HH:MM:SS time_counter at 100 MHz (10 ns clock period):
--     - Synchronous reset to 12:00:00 AM
--     - Hold behaviour when en_1hz = '0'
--     - All 86,400 seconds of a full 24-hour day (12:00:00 AM .. 11:59:59 PM)
--     - Manual toggle_pm (BTNR), adj_hour (BTNU), and adj_min (BTNL) pulses
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_time_counter is
end entity tb_time_counter;

architecture sim of tb_time_counter is
    constant CLK_PERIOD : time := 10 ns; -- 100 MHz

    signal clk        : std_logic := '0';
    signal rst        : std_logic := '1';
    signal en_1hz     : std_logic := '0';
    signal adj_hour   : std_logic := '0';
    signal adj_min    : std_logic := '0';
    signal toggle_pm  : std_logic := '0';
    signal is_pm      : std_logic;
    signal hour_tens  : unsigned(3 downto 0);
    signal hour_units : unsigned(3 downto 0);
    signal min_tens   : unsigned(3 downto 0);
    signal min_units  : unsigned(3 downto 0);
    signal sec_tens   : unsigned(3 downto 0);
    signal sec_units  : unsigned(3 downto 0);
    signal sim_done   : boolean := false;
begin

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

    dut : entity work.time_counter
        port map (
            clk        => clk,
            rst        => rst,
            en_1hz     => en_1hz,
            adj_hour   => adj_hour,
            adj_min    => adj_min,
            toggle_pm  => toggle_pm,
            is_pm      => is_pm,
            hour_tens  => hour_tens,
            hour_units => hour_units,
            min_tens   => min_tens,
            min_units  => min_units,
            sec_tens   => sec_tens,
            sec_units  => sec_units
        );

    stim_proc : process
        variable expected_h24 : natural;
        variable expected_h12 : natural;
        variable expected_m   : natural;
        variable expected_s   : natural;
        variable expected_pm  : std_logic;
    begin
        -- 1. Hold reset for 3 cycles and verify 12:00:00 AM
        rst       <= '1';
        en_1hz    <= '0';
        adj_hour  <= '0';
        adj_min   <= '0';
        toggle_pm <= '0';
        for i in 1 to 3 loop
            wait until rising_edge(clk);
        end loop;
        wait for 1 ns;

        assert (is_pm = '0' and
                hour_tens = 1 and hour_units = 2 and
                min_tens  = 0 and min_units  = 0 and
                sec_tens  = 0 and sec_units  = 0)
            report "FAIL: Reset did not initialise time to 12:00:00 AM"
            severity failure;

        -- 2. Release reset with en_1hz = '0' and confirm counter holds steady
        rst <= '0';
        for i in 1 to 5 loop
            wait until rising_edge(clk);
        end loop;
        wait for 1 ns;

        assert (is_pm = '0' and
                hour_tens = 1 and hour_units = 2 and
                min_tens  = 0 and min_units  = 0 and
                sec_tens  = 0 and sec_units  = 0)
            report "FAIL: Counter changed while en_1hz = '0'"
            severity failure;

        -- 3. Step through all 86,400 seconds (12:00:00 AM .. 11:59:59 PM -> 12:00:00 AM)
        en_1hz <= '1';
        for total_sec in 1 to 86400 loop
            wait until rising_edge(clk);
            wait for 1 ns;

            expected_h24 := (total_sec mod 86400) / 3600;
            expected_m   := ((total_sec mod 86400) mod 3600) / 60;
            expected_s   := (total_sec mod 86400) mod 60;

            if expected_h24 < 12 then
                expected_pm := '0';
            else
                expected_pm := '1';
            end if;

            if (expected_h24 mod 12) = 0 then
                expected_h12 := 12;
            else
                expected_h12 := expected_h24 mod 12;
            end if;

            assert is_pm = expected_pm and
                   to_integer(hour_tens)  = (expected_h12 / 10) and
                   to_integer(hour_units) = (expected_h12 mod 10) and
                   to_integer(min_tens)   = (expected_m / 10) and
                   to_integer(min_units)  = (expected_m mod 10) and
                   to_integer(sec_tens)   = (expected_s / 10) and
                   to_integer(sec_units)  = (expected_s mod 10)
                report "FAIL at second " & integer'image(total_sec)
                severity failure;
        end loop;

        -- 4. Test manual AM/PM toggle (BTNR)
        en_1hz    <= '0';
        toggle_pm <= '1';
        wait until rising_edge(clk);
        toggle_pm <= '0';
        wait for 1 ns;
        assert is_pm = '1' and hour_tens = 1 and hour_units = 2
            report "FAIL: toggle_pm did not switch AM -> PM"
            severity failure;

        -- 5. Test manual Hour adjustment (BTNU): 12 -> 01 -> ... -> 12 (12 presses)
        for step in 1 to 12 loop
            adj_hour <= '1';
            wait until rising_edge(clk);
            adj_hour <= '0';
            wait for 1 ns;

            if step = 12 then
                expected_h12 := 12;
            else
                expected_h12 := step;
            end if;

            assert to_integer(hour_tens) = (expected_h12 / 10) and
                   to_integer(hour_units) = (expected_h12 mod 10) and
                   is_pm = '1'
                report "FAIL: adj_hour mismatch at step " & integer'image(step)
                severity failure;
        end loop;

        -- 6. Test manual Minute adjustment (BTNL): 00 -> 01 -> ... -> 59 -> 00 (60 presses)
        for step in 1 to 60 loop
            adj_min <= '1';
            wait until rising_edge(clk);
            adj_min <= '0';
            wait for 1 ns;

            expected_m := step mod 60;
            assert to_integer(min_tens) = (expected_m / 10) and
                   to_integer(min_units) = (expected_m mod 10) and
                   hour_tens = 1 and hour_units = 2
                report "FAIL: adj_min mismatch at step " & integer'image(step)
                severity failure;
        end loop;

        -- 7. Test synchronous reset mid-run
        rst <= '1';
        wait until rising_edge(clk);
        wait for 1 ns;
        assert (is_pm = '0' and
                hour_tens = 1 and hour_units = 2 and
                min_tens  = 0 and min_units  = 0 and
                sec_tens  = 0 and sec_units  = 0)
            report "FAIL: Mid-run reset did not return to 12:00:00 AM"
            severity failure;

        report "PASS: tb_time_counter verified 86,400s 12-hour AM/PM cycle, BTNR/BTNU/BTNL adjustments, and reset!"
            severity note;

        sim_done <= true;
        wait;
    end process stim_proc;

end architecture sim;
