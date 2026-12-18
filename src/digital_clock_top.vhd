--------------------------------------------------------------------------------
-- Module: digital_clock_top
-- Description:
--   Top-level 24-hour digital clock (HH:MM:SS) using a single synchronous
--   100 MHz clock domain across all blocks. No derived clocks are generated;
--   all sub-blocks share `clk` and operate via single-cycle clock enables.
--
--   Display format on Digilent Nexys 4 DDR (8-digit display, AN[7]..AN[0]):
--     an(7) = Unused (OFF)
--     an(6) = Unused (OFF)
--     an(5) = Hour tens
--     an(4) = Hour units
--     an(3) = Minute tens
--     an(2) = Minute units
--     an(1) = Second tens
--     an(0) = Second units (rightmost / last digit, with decimal point `dp` lit)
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
        clk : in  std_logic;                    -- 100 MHz single global clock (Nexys 4 DDR E3)
        rst : in  std_logic;                    -- Active-high reset (Nexys 4 DDR BTNC N17; synchronized internally)
        seg : out std_logic_vector(6 downto 0); -- Active-low 7-segment outputs (g..a = CG..CA)
        dp  : out std_logic;                    -- Active-low decimal point (lit on rightmost digit an(0))
        an  : out std_logic_vector(7 downto 0)  -- Active-low 8-digit anode enables (an(7:6) held off)
    );
end entity digital_clock_top;

architecture rtl of digital_clock_top is
    -- Bit 0 = '1' lights the decimal point on the rightmost / last digit (sec_units / an(0))
    constant DP_MASK_LAST_DIGIT : std_logic_vector(5 downto 0) := "000001";

    -- Two-stage synchronizer for external pushbutton reset into the 100 MHz clock domain
    signal rst_meta : std_logic := '0';
    signal rst_sync : std_logic := '0';
    attribute ASYNC_REG : string;
    attribute ASYNC_REG of rst_meta : signal is "TRUE";
    attribute ASYNC_REG of rst_sync : signal is "TRUE";

    signal tick_1hz  : std_logic;
    signal tick_scan : std_logic;

    signal hour_tens  : unsigned(3 downto 0);
    signal hour_units : unsigned(3 downto 0);
    signal min_tens   : unsigned(3 downto 0);
    signal min_units  : unsigned(3 downto 0);
    signal sec_tens   : unsigned(3 downto 0);
    signal sec_units  : unsigned(3 downto 0);
begin

    -- Synchronize external active-high reset button to the 100 MHz clock domain
    p_rst_sync : process (clk)
    begin
        if rising_edge(clk) then
            rst_meta <= rst;
            rst_sync <= rst_meta;
        end if;
    end process p_rst_sync;

    -- 1 Hz synchronous clock-enable generator (100 MHz domain)
    u_tick_1hz : entity work.clock_enable_gen
        generic map (
            CLK_FREQ_HZ  => CLK_FREQ_HZ,
            TICK_FREQ_HZ => 1
        )
        port map (
            clk  => clk,
            rst  => rst_sync,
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
            rst  => rst_sync,
            tick => tick_scan
        );

    -- 24-hour HH:MM:SS synchronous BCD time counter (100 MHz domain)
    u_time_counter : entity work.time_counter
        port map (
            clk        => clk,
            rst        => rst_sync,
            en_1hz     => tick_1hz,
            hour_tens  => hour_tens,
            hour_units => hour_units,
            min_tens   => min_tens,
            min_units  => min_units,
            sec_tens   => sec_tens,
            sec_units  => sec_units
        );

    -- 8-digit Nexys 4 DDR multiplexed 7-segment display controller (6 active digits, 100 MHz domain)
    u_display_ctrl : entity work.display_controller
        port map (
            clk     => clk,
            rst     => rst_sync,
            en_scan => tick_scan,
            d0      => sec_units,  -- AN[0] (rightmost / last digit)
            d1      => sec_tens,   -- AN[1]
            d2      => min_units,  -- AN[2]
            d3      => min_tens,   -- AN[3]
            d4      => hour_units, -- AN[4]
            d5      => hour_tens,  -- AN[5] (leftmost active digit)
            dp_mask => DP_MASK_LAST_DIGIT,
            seg     => seg,
            dp      => dp,
            an      => an
        );

end architecture rtl;
