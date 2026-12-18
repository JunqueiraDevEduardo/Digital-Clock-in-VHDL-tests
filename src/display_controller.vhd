--------------------------------------------------------------------------------
-- Module: display_controller
-- Description:
--   Fully synchronous 8-digit multiplexed 7-segment display controller for the
--   Digilent Nexys 4 DDR, running on the global 100 MHz clock. Uses a 1-cycle
--   synchronous `en_scan` pulse to step through all 8 digits (0..7). Registers
--   `seg`, `dp`, and `an` on the same clock edge so digit transitions are
--   glitch-free and phase-aligned.
--
--   Physical digit mapping on Nexys 4 DDR (AN[7] leftmost .. AN[0] rightmost):
--     d7 / an(7) : 'A' or 'P'   (leftmost digit)
--     d6 / an(6) : 'M'
--     d5 / an(5) : Hour tens
--     d4 / an(4) : Hour units   (dp lit -> HH.)
--     d3 / an(3) : Minute tens
--     d2 / an(2) : Minute units (dp lit -> MM.)
--     d1 / an(1) : Second tens
--     d0 / an(0) : Second units (rightmost digit)
--
--   `dp_mask(i) = '1'` turns ON the decimal point (`dp = '0'`, active-low) when
--   digit `i` (`an(i)`) is being displayed.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity display_controller is
    port (
        clk     : in  std_logic;
        rst     : in  std_logic; -- Synchronous active-high reset
        en_scan : in  std_logic; -- 1-cycle synchronous digit-advance pulse
        d0      : in  unsigned(3 downto 0); -- AN[0] (rightmost: sec_units)
        d1      : in  unsigned(3 downto 0); -- AN[1] (sec_tens)
        d2      : in  unsigned(3 downto 0); -- AN[2] (min_units)
        d3      : in  unsigned(3 downto 0); -- AN[3] (min_tens)
        d4      : in  unsigned(3 downto 0); -- AN[4] (hour_units)
        d5      : in  unsigned(3 downto 0); -- AN[5] (hour_tens)
        d6      : in  unsigned(3 downto 0); -- AN[6] ('M')
        d7      : in  unsigned(3 downto 0); -- AN[7] (leftmost: 'A' or 'P')
        dp_mask : in  std_logic_vector(7 downto 0); -- Active-high per-digit decimal point enable
        seg     : out std_logic_vector(6 downto 0); -- Active-low segments g..a
        dp      : out std_logic;                    -- Active-low decimal point ('0' = ON)
        an      : out std_logic_vector(7 downto 0)  -- Active-low 8-digit anodes ('0' = active)
    );
end entity display_controller;

architecture rtl of display_controller is
    signal digit_idx   : natural range 0 to 7 := 0;
    signal current_bcd : unsigned(3 downto 0) := (others => '0');
    signal an_reg      : std_logic_vector(7 downto 0) := (others => '1');
    signal dp_reg      : std_logic := '1';
begin

    -- Select character/BCD code for the active scan index (feeds synchronous decoder)
    with digit_idx select
        current_bcd <= d0 when 0,
                       d1 when 1,
                       d2 when 2,
                       d3 when 3,
                       d4 when 4,
                       d5 when 5,
                       d6 when 6,
                       d7 when others;

    -- Synchronous 7-segment decoder (1-cycle latency on 100 MHz clk)
    u_decoder : entity work.seven_seg_decoder
        port map (
            clk => clk,
            rst => rst,
            bcd => current_bcd,
            seg => seg
        );

    -- Synchronous 8-digit scanner + phase-aligned anode & decimal-point registers
    process (clk)
        variable an_next : std_logic_vector(7 downto 0);
    begin
        if rising_edge(clk) then
            if rst = '1' then
                digit_idx <= 0;
                an_reg    <= (others => '1'); -- All 8 digits off
                dp_reg    <= '1';             -- Decimal point off
            else
                -- Register anodes & decimal point to match u_decoder's 1-cycle latency
                an_next            := (others => '1');
                an_next(digit_idx) := '0'; -- Active-low select for current digit (0..7)
                an_reg             <= an_next;
                dp_reg             <= not dp_mask(digit_idx); -- Active-low decimal point

                -- Advance to next digit on synchronous scan enable
                if en_scan = '1' then
                    if digit_idx = 7 then
                        digit_idx <= 0;
                    else
                        digit_idx <= digit_idx + 1;
                    end if;
                end if;
            end if;
        end if;
    end process;

    an <= an_reg;
    dp <= dp_reg;

end architecture rtl;
