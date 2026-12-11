--------------------------------------------------------------------------------
-- Testbench: tb_digital_clock_top
-- Description:
--   Self-checking integration testbench for digital_clock_top.
--   Runs on a 100 MHz (10 ns period) single clock with scaled frequency
--   generics so multiple seconds and full 6-digit display scans are verified
--   quickly:
--     - Verifies synchronous reset blanks display (an = "111111", seg = "1111111", dp = '1')
--     - Verifies 6-digit scanning order (an(0) .. an(5))
--     - Verifies active-low decimal point `dp = '0'` is lit ONLY on the last
--       digit (`an = "011111"` / sec_units)
--     - Verifies 7-segment codes match HH:MM:SS as seconds and minutes advance
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_digital_clock_top is
end entity tb_digital_clock_top;

architecture sim of tb_digital_clock_top is
    constant CLK_PERIOD   : time     := 10 ns; -- 100 MHz clock
    -- Scaled generics for fast simulation:
    --   1 simulated second = 60 clk cycles
    --   1 digit scan step  = 5 clk cycles (so all 6 digits scan twice per second)
    constant SIM_CLK_HZ   : positive := 60;
    constant SIM_SCAN_HZ  : positive := 12;

    signal clk      : std_logic := '0';
    signal rst      : std_logic := '1';
    signal seg      : std_logic_vector(6 downto 0);
    signal dp       : std_logic;
    signal an       : std_logic_vector(5 downto 0);
    signal sim_done : boolean := false;

    function expected_seg(d : natural) return std_logic_vector is
    begin
        case d is
            when 0      => return "1000000";
            when 1      => return "1111001";
            when 2      => return "0100100";
            when 3      => return "0110000";
            when 4      => return "0011001";
            when 5      => return "0010010";
            when 6      => return "0000010";
            when 7      => return "1111000";
            when 8      => return "0000000";
            when 9      => return "0010000";
            when others => return "1111111";
        end case;
    end function;

    type digit_array_t is array (0 to 5) of natural;
begin

    clk <= not clk after CLK_PERIOD / 2 when not sim_done else '0';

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

    stim_proc : process
        variable observed_digits : digit_array_t;
        variable observed_mask   : std_logic_vector(5 downto 0);
        variable sec_count       : natural;
        variable exp_digits      : digit_array_t;

        function decode_seg(s : std_logic_vector(6 downto 0)) return natural is
        begin
            for d in 0 to 9 loop
                if s = expected_seg(d) then
                    return d;
                end if;
            end loop;
            return 99;
        end function;

        procedure check_displayed_time(
            h_t, h_u, m_t, m_u, s_t, s_u : natural
        ) is
            variable seen : std_logic_vector(5 downto 0) := (others => '0');
            variable idx  : integer;
        begin
            exp_digits := (h_t, h_u, m_t, m_u, s_t, s_u);

            -- Sample across 30 clock cycles (one full 6-digit scan = 6 * 5 = 30 cycles)
            for cyc in 1 to 30 loop
                wait until rising_edge(clk);
                wait for 1 ns;

                case an is
                    when "111110" => idx := 0;
                    when "111101" => idx := 1;
                    when "111011" => idx := 2;
                    when "110111" => idx := 3;
                    when "101111" => idx := 4;
                    when "011111" => idx := 5;
                    when others =>
                        assert false
                            report "FAIL: Invalid anode pattern " & integer'image(to_integer(unsigned(an)))
                            severity failure;
                        idx := 0;
                end case;

                seen(idx) := '1';

                -- Verify decimal point is lit ('0') ONLY on the last digit (idx = 5)
                if idx = 5 then
                    assert dp = '0'
                        report "FAIL: Expected decimal point ON ('0') on last digit (an(5))"
                        severity failure;
                else
                    assert dp = '1'
                        report "FAIL: Expected decimal point OFF ('1') on digit " & integer'image(idx)
                        severity failure;
                end if;

                -- Verify 7-segment pattern matches expected BCD digit
                assert seg = expected_seg(exp_digits(idx))
                    report "FAIL on digit " & integer'image(idx) &
                           ": expected " & integer'image(exp_digits(idx)) &
                           " got " & integer'image(decode_seg(seg))
                    severity failure;
            end loop;

            assert seen = "111111"
                report "FAIL: Not all 6 digits were scanned during refresh window"
                severity failure;
        end procedure;
    begin
        -- 1. Synchronous reset verification
        rst <= '1';
        for i in 1 to 3 loop
            wait until rising_edge(clk);
        end loop;
        wait for 1 ns;

        assert an = "111111" and seg = "1111111" and dp = '1'
            report "FAIL: Display outputs not blanked during synchronous reset"
            severity failure;

        -- 2. Release reset and let outputs stabilize for 1 clock cycle (pipeline latency)
        rst <= '0';
        wait until rising_edge(clk);

        -- Verify 00:00:00 is displayed right after reset (cycles 2..31, before tick_1hz at cycle 60)
        check_displayed_time(0, 0, 0, 0, 0, 0);

        -- Advance to cycle 63 (just after 1st tick_1hz at cycle 60 + 1 cycle register update)
        for i in 1 to 32 loop
            wait until rising_edge(clk);
        end loop;

        -- Verify 00:00:01 (cycles 64..93, safely within second 1: cycles 62..121)
        check_displayed_time(0, 0, 0, 0, 0, 1);

        -- Advance from cycle 93 to cycle 603 (3 cycles into second 10 -> 00:00:10)
        for i in 1 to (8 * SIM_CLK_HZ + 30) loop
            wait until rising_edge(clk);
        end loop;
        check_displayed_time(0, 0, 0, 0, 1, 0);

        -- Advance from cycle 633 to cycle 3603 (3 cycles into second 60 -> 00:01:00)
        for i in 1 to (49 * SIM_CLK_HZ + 30) loop
            wait until rising_edge(clk);
        end loop;

        -- Verify 00:01:00 (minute rollover on 6-digit display + dp on last digit)
        check_displayed_time(0, 0, 0, 1, 0, 0);

        -- Verify mid-run synchronous reset blanks display and returns to 00:00:00
        rst <= '1';
        wait until rising_edge(clk);
        wait for 1 ns;
        assert an = "111111" and seg = "1111111" and dp = '1'
            report "FAIL: Mid-run synchronous reset did not blank display"
            severity failure;

        rst <= '0';
        wait until rising_edge(clk);
        check_displayed_time(0, 0, 0, 0, 0, 0);

        report "PASS: tb_digital_clock_top verified 6-digit HH:MM:SS display, last-digit decimal point, and reset!"
            severity note;

        sim_done <= true;
        wait;
    end process;

end architecture sim;
