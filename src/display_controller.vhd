--------------------------------------------------------------------------------
-- Module: display_controller
-- Description:
--   Fully synchronous 6-digit multiplexed 7-segment display controller running
--   on the global 100 MHz clock. Uses a 1-cycle synchronous `en_scan` pulse to
--   step through digits 0..5 (HH:MM:SS). Registers `seg`, `dp`, and `an` on the
--   same clock edge so digit transitions are glitch-free and phase-aligned.
--
--   Digit mapping:
--     d0 / an(0) : Hour tens   (leftmost)
--     d1 / an(1) : Hour units
--     d2 / an(2) : Minute tens
--     d3 / an(3) : Minute units
--     d4 / an(4) : Second tens
--     d5 / an(5) : Second units (rightmost / last digit)
--
--   `dp_mask(i) = '1'` turns ON the decimal point (`dp = '0'`, active-low) when
--   digit `i` is being displayed.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity display_controller is
    port (
        clk     : in  std_logic;
        rst     : in  std_logic; -- Synchronous active-high reset
        en_scan : in  std_logic; -- 1-cycle synchronous digit-advance pulse
        d0      : in  unsigned(3 downto 0); -- Hour tens
        d1      : in  unsigned(3 downto 0); -- Hour units
        d2      : in  unsigned(3 downto 0); -- Minute tens
        d3      : in  unsigned(3 downto 0); -- Minute units
        d4      : in  unsigned(3 downto 0); -- Second tens
        d5      : in  unsigned(3 downto 0); -- Second units (last digit)
        dp_mask : in  std_logic_vector(5 downto 0); -- Active-high per-digit decimal point enable
        seg     : out std_logic_vector(6 downto 0); -- Active-low segments g..a
        dp      : out std_logic;                    -- Active-low decimal point ('0' = ON)
        an      : out std_logic_vector(5 downto 0)  -- Active-low digit anodes ('0' = active)
    );
end entity display_controller;

architecture rtl of display_controller is
    signal digit_idx   : natural range 0 to 5 := 0;
    signal current_bcd : unsigned(3 downto 0) := (others => '0');
    signal an_reg      : std_logic_vector(5 downto 0) := (others => '1');
    signal dp_reg      : std_logic := '1';
begin

    -- Select BCD digit for the active scan index (feeds synchronous decoder)
    with digit_idx select
        current_bcd <= d0 when 0,
                       d1 when 1,
                       d2 when 2,
                       d3 when 3,
                       d4 when 4,
                       d5 when others;

    -- Synchronous 7-segment decoder (1-cycle latency on 100 MHz clk)
    u_decoder : entity work.seven_seg_decoder
        port map (
            clk => clk,
            rst => rst,
            bcd => current_bcd,
            seg => seg
        );

    -- Synchronous digit scanner + phase-aligned anode & decimal-point registers
    process (clk)
        variable an_next : std_logic_vector(5 downto 0);
    begin
        if rising_edge(clk) then
            if rst = '1' then
                digit_idx <= 0;
                an_reg    <= (others => '1'); -- All digits off
                dp_reg    <= '1';             -- Decimal point off
            else
                -- Register anodes & decimal point to match u_decoder's 1-cycle latency
                an_next            := (others => '1');
                an_next(digit_idx) := '0'; -- Active-low select for current digit
                an_reg             <= an_next;
                dp_reg             <= not dp_mask(digit_idx); -- Active-low decimal point

                -- Advance to next digit on synchronous scan enable
                if en_scan = '1' then
                    if digit_idx = 5 then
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
