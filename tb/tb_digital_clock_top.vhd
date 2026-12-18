--------------------------------------------------------------------------------
-- Testbench: tb_digital_clock_top
-- Description:
--   Self-checking integration testbench for digital_clock_top.
--   Runs on a 100 MHz (10 ns period) single clock with scaled frequency
--   generics so multiple seconds and full 6-digit display scans are verified
--   quickly:
--     - Verifies synchronous reset blanks display (an = "11111111", seg = "1111111", dp = '1')
--     - Verifies 6 active digits scan on an(0)..an(5) while an(7:6) stay OFF ("11")
--     - Verifies Nexys 4 DDR left-to-right mapping:
--         an(5)=H_tens, an(4)=H_units, an(3)=M_tens, an(2)=M_units, an(1)=S_tens, an(0)=S_units
--     - Verifies active-low decimal point `dp = '0'` is lit ONLY on the rightmost
--       / last digit (`an = "11111110"` / sec_units)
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
    signal an       : std_logic_vector(7 downto 0);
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
        variable exp_digits : digit_array_t;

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
            -- Physical anode index mapping on Nexys 4 DDR:
            --   idx 0 -> AN[0] (sec_units, rightmost)
            --   idx 1 -> AN[1] (sec_tens)
            --   idx 2 -> AN[2] (min_units)
            --   idx 3 -> AN[3] (min_tens)
            --   idx 4 -> AN[4] (hour_units)
            --   idx 5 -> AN[5] (hour_tens, leftmost active digit)
            exp_digits := (s_u, s_t, m_u, m_t, h_u, h_t);

            -- Sample across 30 clock cycles (one full 6-digit scan = 6 * 5 = 30 cycles)
            for cyc in 1 to 30 loop
                wait until rising_edge(clk);
                wait for 1 ns;

                assert an(7 downto 6) = "11"
                    report "FAIL: Unused Nexys 4 DDR anodes an(7:6) must stay OFF ('11')"
                    severity failure;

                case an is
                    when "11111110" => idx := 0;
                    when "11111101" => idx := 1;
                    when "11111011" => idx := 2;
                    when "11110111" => idx := 3;
                    when "11101111" => idx := 4;
                    when "11011111" => idx := 5;
                    when others =>
                        assert false
                            report "FAIL: Invalid anode pattern " & integer'image(to_integer(unsigned(an)))
                            severity failure;
                        idx := 0;
                end case;

                seen(idx) := '1';

                -- Verify decimal point is lit ('0') ONLY on the rightmost / last digit (idx = 0 / AN[0])
                if idx = 0 then
                    assert dp = '0'
                        report "FAIL: Expected decimal point ON ('0') on rightmost digit (an(0))"
                        severity failure;
                else
                    assert dp = '1'
                        report "FAIL: Expected decimal point OFF ('1') on digit " & integer'image(idx)
                        severity failure;
                end if;

                -- Verify 7-segment pattern matches expected BCD digit
                assert seg = expected_seg(exp_digits(idx))
                    report "FAIL on digit an(" & integer'image(idx) &
                           "): expected " & integer'image(exp_digits(idx)) &
                           " got " & integer'image(decode_seg(seg))
                    severity failure;
            end loop;

            assert seen = "111111"
                report "FAIL: Not all 6 digits were scanned during refresh window"
                severity failure;
        end procedure;
    begin
        -- 1. Synchronous reset verification (hold for 4 cycles: 2-FF sync + 1 submodule reset + margin)
        rst <= '1';
        for i in 1 to 4 loop
            wait until rising_edge(clk);
        end loop;
        wait for 1 ns;

        assert an = "11111111" and seg = "1111111" and dp = '1'
            report "FAIL: Display outputs not blanked during synchronous reset"
            severity failure;

        -- 2. Release reset and wait 3 clock edges (2-FF reset sync release + 1 display pipeline cycle)
        rst <= '0';
        for i in 1 to 3 loop
            wait until rising_edge(clk);
        end loop;

        -- Verify 00:00:00 is displayed right after reset (active cycles 2..31, before tick_1hz at cycle 60)
        check_displayed_time(0, 0, 0, 0, 0, 0);

        -- Advance to active cycle 63 (just after 1st tick_1hz at cycle 60 + 1 cycle register update)
        for i in 1 to 32 loop
            wait until rising_edge(clk);
        end loop;

        -- Verify 00:00:01 (active cycles 64..93, safely within second 1: cycles 62..121)
        check_displayed_time(0, 0, 0, 0, 0, 1);

        -- Advance from active cycle 93 to cycle 603 (3 cycles into second 10 -> 00:00:10)
        for i in 1 to (8 * SIM_CLK_HZ + 30) loop
            wait until rising_edge(clk);
        end loop;
        check_displayed_time(0, 0, 0, 0, 1, 0);

        -- Advance from active cycle 633 to cycle 3603 (3 cycles into second 60 -> 00:01:00)
        for i in 1 to (49 * SIM_CLK_HZ + 30) loop
            wait until rising_edge(clk);
        end loop;

        -- Verify 00:01:00 (minute rollover on Nexys 4 DDR 8-digit display + dp on rightmost digit)
        check_displayed_time(0, 0, 0, 1, 0, 0);

        -- Verify mid-run reset blanks all 8 digits (3 cycles: 2-FF sync + 1 submodule reset)
        rst <= '1';
        for i in 1 to 3 loop
            wait until rising_edge(clk);
        end loop;
        wait for 1 ns;
        assert an = "11111111" and seg = "1111111" and dp = '1'
            report "FAIL: Mid-run synchronous reset did not blank display"
            severity failure;

        -- Release reset and confirm clean restart at 00:00:00
        rst <= '0';
        for i in 1 to 3 loop
            wait until rising_edge(clk);
        end loop;
        check_displayed_time(0, 0, 0, 0, 0, 0);

        report "PASS: tb_digital_clock_top verified Nexys 4 DDR 8-digit HH:MM:SS display, last-digit dp, and reset!"
            severity note;

        sim_done <= true;
        wait;
    end process;

end architecture sim;
