--------------------------------------------------------------------------------
-- Testbench: tb_time_counter
-- Description:
--   Self-checking testbench verifying the synchronous 24-hour HH:MM:SS
--   time_counter at 100 MHz (10 ns clock period) across an entire 86,400-second
--   day, hold behavior when en_1hz = '0', and synchronous reset.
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
            hour_tens  => hour_tens,
            hour_units => hour_units,
            min_tens   => min_tens,
            min_units  => min_units,
            sec_tens   => sec_tens,
            sec_units  => sec_units
        );

    stim_proc : process
        variable expected_h : natural;
        variable expected_m : natural;
        variable expected_s : natural;
    begin
        -- 1. Hold reset for 3 cycles and verify 00:00:00
        rst    <= '1';
        en_1hz <= '0';
        for i in 1 to 3 loop
            wait until rising_edge(clk);
        end loop;
        wait for 1 ns;

        assert (hour_tens = 0 and hour_units = 0 and
                min_tens  = 0 and min_units  = 0 and
                sec_tens  = 0 and sec_units  = 0)
            report "FAIL: Reset did not clear time to 00:00:00"
            severity failure;

        -- 2. Release reset with en_1hz = '0' and confirm counter holds steady
        rst <= '0';
        for i in 1 to 5 loop
            wait until rising_edge(clk);
        end loop;
        wait for 1 ns;

        assert (hour_tens = 0 and hour_units = 0 and
                min_tens  = 0 and min_units  = 0 and
                sec_tens  = 0 and sec_units  = 0)
            report "FAIL: Counter changed while en_1hz = '0'"
            severity failure;

        -- 3. Step through all 86,400 seconds of a 24-hour day (00:00:00 .. 23:59:59 -> 00:00:00)
        en_1hz <= '1';
        for total_sec in 1 to 86400 loop
            wait until rising_edge(clk);
            wait for 1 ns;

            expected_h := (total_sec mod 86400) / 3600;
            expected_m := ((total_sec mod 86400) mod 3600) / 60;
            expected_s := (total_sec mod 86400) mod 60;

            assert to_integer(hour_tens)  = (expected_h / 10) and
                   to_integer(hour_units) = (expected_h mod 10) and
                   to_integer(min_tens)   = (expected_m / 10) and
                   to_integer(min_units)  = (expected_m mod 10) and
                   to_integer(sec_tens)   = (expected_s / 10) and
                   to_integer(sec_units)  = (expected_s mod 10)
                report "FAIL at second " & integer'image(total_sec) &
                       ": expected " & integer'image(expected_h) & ":" &
                       integer'image(expected_m) & ":" & integer'image(expected_s) &
                       " got " & integer'image(to_integer(hour_tens)) &
                       integer'image(to_integer(hour_units)) & ":" &
                       integer'image(to_integer(min_tens)) &
                       integer'image(to_integer(min_units)) & ":" &
                       integer'image(to_integer(sec_tens)) &
                       integer'image(to_integer(sec_units))
                severity failure;
        end loop;

        -- 4. Advance a few seconds then test synchronous reset mid-run
        for i in 1 to 125 loop
            wait until rising_edge(clk);
        end loop;
        wait for 1 ns;
        assert (min_units = 2 and sec_tens = 0 and sec_units = 5)
            report "FAIL: Expected 00:02:05 after 125 seconds"
            severity failure;

        rst <= '1';
        wait until rising_edge(clk);
        wait for 1 ns;
        assert (hour_tens = 0 and hour_units = 0 and
                min_tens  = 0 and min_units  = 0 and
                sec_tens  = 0 and sec_units  = 0)
            report "FAIL: Mid-run synchronous reset did not clear time to 00:00:00"
            severity failure;

        report "PASS: tb_time_counter completed all 86,400-second checks and reset tests!"
            severity note;

        sim_done <= true;
        wait;
    end process;

end architecture sim;
