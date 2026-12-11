--------------------------------------------------------------------------------
-- Module: clock_enable_gen
-- Description:
--   Fully synchronous clock-enable (tick) generator running on the global
--   system clock (100 MHz by default). Generates a single-cycle high pulse on
--   `tick` at TICK_FREQ_HZ so downstream blocks stay in the exact same clock
--   domain without derived/ripple clocks.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity clock_enable_gen is
    generic (
        CLK_FREQ_HZ  : positive := 100_000_000; -- 100 MHz global clock
        TICK_FREQ_HZ : positive := 1            -- Desired enable pulse rate (Hz)
    );
    port (
        clk  : in  std_logic;
        rst  : in  std_logic; -- Synchronous active-high reset
        tick : out std_logic  -- Single-cycle synchronous clock-enable pulse
    );
end entity clock_enable_gen;

architecture rtl of clock_enable_gen is
    constant DIVISOR   : positive := CLK_FREQ_HZ / TICK_FREQ_HZ;
    constant MAX_COUNT : natural  := DIVISOR - 1;

    signal count_reg : natural range 0 to MAX_COUNT := 0;
    signal tick_reg  : std_logic := '0';
begin

    assert (CLK_FREQ_HZ >= TICK_FREQ_HZ)
        report "CLK_FREQ_HZ must be greater than or equal to TICK_FREQ_HZ"
        severity failure;

    assert (CLK_FREQ_HZ mod TICK_FREQ_HZ = 0)
        report "CLK_FREQ_HZ is not an exact integer multiple of TICK_FREQ_HZ; tick rate will be rounded"
        severity warning;

    process (clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                count_reg <= 0;
                tick_reg  <= '0';
            else
                if count_reg = MAX_COUNT then
                    count_reg <= 0;
                    tick_reg  <= '1';
                else
                    count_reg <= count_reg + 1;
                    tick_reg  <= '0';
                end if;
            end if;
        end if;
    end process;

    tick <= tick_reg;

end architecture rtl;
