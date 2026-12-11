--------------------------------------------------------------------------------
-- Module: digital_clock_top
-- Description:
--   Top-level 24-hour digital clock (HH:MM:SS) using a single synchronous
--   100 MHz clock domain across all blocks. No derived clocks are generated;
--   all sub-blocks share `clk` and operate via single-cycle clock enables.
--
--   Display format (6 digits):
--     an(0) = Hour tens
--     an(1) = Hour units
--     an(2) = Minute tens
--     an(3) = Minute units
--     an(4) = Second tens
--     an(5) = Second units (with decimal point `dp` illuminated)
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity digital_clock_top is
    generic (
        CLK_FREQ_HZ  : positive := 100_000_000; -- 100 MHz global system clock
        DISP_SCAN_HZ : positive := 1000         -- 1 kHz digit step (~166.7 Hz full 6-digit refresh)
    );
    port (
        clk : in  std_logic;                    -- 100 MHz single global clock
        rst : in  std_logic;                    -- Synchronous active-high reset
        seg : out std_logic_vector(6 downto 0); -- Active-low 7-segment outputs (g..a)
        dp  : out std_logic;                    -- Active-low decimal point (lit on last digit)
        an  : out std_logic_vector(5 downto 0)  -- Active-low 6-digit anode enables
    );
end entity digital_clock_top;

architecture rtl of digital_clock_top is
    -- Bit 5 = '1' lights the decimal point on the last digit (sec_units / an(5))
    constant DP_MASK_LAST_DIGIT : std_logic_vector(5 downto 0) := "100000";

    signal tick_1hz  : std_logic;
    signal tick_scan : std_logic;

    signal hour_tens  : unsigned(3 downto 0);
    signal hour_units : unsigned(3 downto 0);
    signal min_tens   : unsigned(3 downto 0);
    signal min_units  : unsigned(3 downto 0);
    signal sec_tens   : unsigned(3 downto 0);
    signal sec_units  : unsigned(3 downto 0);
begin

    -- 1 Hz synchronous clock-enable generator (100 MHz domain)
    u_tick_1hz : entity work.clock_enable_gen
        generic map (
            CLK_FREQ_HZ  => CLK_FREQ_HZ,
            TICK_FREQ_HZ => 1
        )
        port map (
            clk  => clk,
            rst  => rst,
            tick => tick_1hz
        );

    -- Display scan synchronous clock-enable generator (100 MHz domain)
    u_tick_disp : entity work.clock_enable_gen
        generic map (
            CLK_FREQ_HZ  => CLK_FREQ_HZ,
            TICK_FREQ_HZ => DISP_SCAN_HZ
        )
        port map (
            clk  => clk,
            rst  => rst,
            tick => tick_scan
        );

    -- 24-hour HH:MM:SS synchronous BCD time counter (100 MHz domain)
    u_time_counter : entity work.time_counter
        port map (
            clk        => clk,
            rst        => rst,
            en_1hz     => tick_1hz,
            hour_tens  => hour_tens,
            hour_units => hour_units,
            min_tens   => min_tens,
            min_units  => min_units,
            sec_tens   => sec_tens,
            sec_units  => sec_units
        );

    -- 6-digit multiplexed 7-segment display controller (100 MHz domain)
    u_display_ctrl : entity work.display_controller
        port map (
            clk     => clk,
            rst     => rst,
            en_scan => tick_scan,
            d0      => hour_tens,
            d1      => hour_units,
            d2      => min_tens,
            d3      => min_units,
            d4      => sec_tens,
            d5      => sec_units,
            dp_mask => DP_MASK_LAST_DIGIT,
            seg     => seg,
            dp      => dp,
            an      => an
        );

end architecture rtl;
