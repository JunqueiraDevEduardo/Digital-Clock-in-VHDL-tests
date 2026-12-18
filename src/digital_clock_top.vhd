--------------------------------------------------------------------------------
-- Module: digital_clock_top
-- Description:
--   Top-level 12-hour AM/PM digital clock (AM/PM HH.MM.SS) using a single
--   synchronous 100 MHz clock domain across all blocks. No derived clocks are
--   generated; all sub-blocks share `clk` and operate via single-cycle clock
--   enables and debounced pushbutton pulses.
--
--   Display format on Digilent Nexys 4 DDR (8-digit display, AN[7]..AN[0]):
--     an(7) = 'A' (AM) or 'P' (PM)
--     an(6) = 'M'
--     an(5) = Hour tens
--     an(4) = Hour units   (decimal point ON -> HH.)
--     an(3) = Minute tens
--     an(2) = Minute units (decimal point ON -> MM.)
--     an(1) = Second tens
--     an(0) = Second units
--
--   Pushbuttons on Digilent Nexys 4 DDR (all active-high):
--     rst      (BTNC / N17) : Reset clock to 12:00:00 AM
--     btn_ampm (BTNR / M17) : Toggle AM <-> PM
--     btn_hour (BTNU / M18) : Adjust Hours (+1, wraps 12 -> 01)
--     btn_min  (BTNL / P17) : Adjust Minutes (+1, wraps 59 -> 00)
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity digital_clock_top is
    generic (
        CLK_FREQ_HZ     : positive := 100_000_000; -- 100 MHz global system clock
        DISP_SCAN_HZ    : positive := 1000;        -- 1 kHz digit step (125 Hz full 8-digit refresh)
        DEBOUNCE_CYCLES : positive := 2_000_000    -- 20 ms pushbutton debounce at 100 MHz
    );
    port (
        clk      : in  std_logic;                    -- 100 MHz single global clock (Nexys 4 DDR E3)
        rst      : in  std_logic;                    -- Active-high reset (BTNC / N17)
        btn_ampm : in  std_logic;                    -- Active-high AM/PM toggle (BTNR / M17)
        btn_hour : in  std_logic;                    -- Active-high hour adjust +1 (BTNU / M18)
        btn_min  : in  std_logic;                    -- Active-high minute adjust +1 (BTNL / P17)
        seg      : out std_logic_vector(6 downto 0); -- Active-low 7-segment outputs (CG..CA)
        dp       : out std_logic;                    -- Active-low decimal point (lit on HH. and MM.)
        an       : out std_logic_vector(7 downto 0)  -- Active-low 8-digit anode enables (AN[7:0])
    );
end entity digital_clock_top;

architecture rtl of digital_clock_top is
    -- Decimal points ON on AN[4] (hour_units) and AN[2] (min_units) to show HH.MM.SS
    constant DP_MASK_HH_MM_SS : std_logic_vector(7 downto 0) := "00010100";

    -- Special 4-bit character codes for seven_seg_decoder
    constant CHAR_A : unsigned(3 downto 0) := "1010";
    constant CHAR_P : unsigned(3 downto 0) := "1011";
    constant CHAR_M : unsigned(3 downto 0) := "1100";

    -- Two-stage synchroniser for external pushbutton reset into the 100 MHz clock domain
    signal rst_meta : std_logic := '0';
    signal rst_sync : std_logic := '0';
    attribute ASYNC_REG : string;
    attribute ASYNC_REG of rst_meta : signal is "TRUE";
    attribute ASYNC_REG of rst_sync : signal is "TRUE";

    signal tick_1hz   : std_logic;
    signal tick_scan  : std_logic;
    signal ampm_pulse : std_logic;
    signal hour_pulse : std_logic;
    signal min_pulse  : std_logic;

    signal is_pm      : std_logic;
    signal ampm_char  : unsigned(3 downto 0);
    signal hour_tens  : unsigned(3 downto 0);
    signal hour_units : unsigned(3 downto 0);
    signal min_tens   : unsigned(3 downto 0);
    signal min_units  : unsigned(3 downto 0);
    signal sec_tens   : unsigned(3 downto 0);
    signal sec_units  : unsigned(3 downto 0);
begin

    -- Synchronise external active-high reset button to the 100 MHz clock domain
    p_rst_sync : process (clk)
    begin
        if rising_edge(clk) then
            rst_meta <= rst;
            rst_sync <= rst_meta;
        end if;
    end process p_rst_sync;

    -- Synchronous pushbutton debouncers & rising-edge one-shots (100 MHz domain)
    u_deb_ampm : entity work.button_debouncer
        generic map (
            DEBOUNCE_CYCLES => DEBOUNCE_CYCLES
        )
        port map (
            clk    => clk,
            rst    => rst_sync,
            btn_in => btn_ampm,
            pulse  => ampm_pulse
        );

    u_deb_hour : entity work.button_debouncer
        generic map (
            DEBOUNCE_CYCLES => DEBOUNCE_CYCLES
        )
        port map (
            clk    => clk,
            rst    => rst_sync,
            btn_in => btn_hour,
            pulse  => hour_pulse
        );

    u_deb_min : entity work.button_debouncer
        generic map (
            DEBOUNCE_CYCLES => DEBOUNCE_CYCLES
        )
        port map (
            clk    => clk,
            rst    => rst_sync,
            btn_in => btn_min,
            pulse  => min_pulse
        );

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

    -- 12-hour AM/PM HH:MM:SS synchronous BCD time counter (100 MHz domain)
    u_time_counter : entity work.time_counter
        port map (
            clk        => clk,
            rst        => rst_sync,
            en_1hz     => tick_1hz,
            adj_hour   => hour_pulse,
            adj_min    => min_pulse,
            toggle_pm  => ampm_pulse,
            is_pm      => is_pm,
            hour_tens  => hour_tens,
            hour_units => hour_units,
            min_tens   => min_tens,
            min_units  => min_units,
            sec_tens   => sec_tens,
            sec_units  => sec_units
        );

    -- Select 'A' or 'P' for leftmost digit AN[7]
    ampm_char <= CHAR_P when is_pm = '1' else CHAR_A;

    -- 8-digit Nexys 4 DDR multiplexed 7-segment display controller (100 MHz domain)
    u_display_ctrl : entity work.display_controller
        port map (
            clk     => clk,
            rst     => rst_sync,
            en_scan => tick_scan,
            d0      => sec_units,  -- AN[0] (rightmost)
            d1      => sec_tens,   -- AN[1]
            d2      => min_units,  -- AN[2] (with decimal point -> MM.)
            d3      => min_tens,   -- AN[3]
            d4      => hour_units, -- AN[4] (with decimal point -> HH.)
            d5      => hour_tens,  -- AN[5]
            d6      => CHAR_M,     -- AN[6] ('M')
            d7      => ampm_char,  -- AN[7] (leftmost: 'A' or 'P')
            dp_mask => DP_MASK_HH_MM_SS,
            seg     => seg,
            dp      => dp,
            an      => an
        );

end architecture rtl;
