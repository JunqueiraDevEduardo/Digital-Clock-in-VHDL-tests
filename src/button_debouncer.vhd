--------------------------------------------------------------------------------
-- Module: button_debouncer
-- Description:
--   Fully synchronous pushbutton synchroniser, debouncer, and rising-edge
--   one-shot pulse generator running in the global 100 MHz clock domain.
--   Outputs a single 100 MHz clock-cycle pulse on `pulse` each time the
--   active-high pushbutton transitions cleanly from '0' to '1'.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity button_debouncer is
    generic (
        DEBOUNCE_CYCLES : positive := 2_000_000 -- 20 ms at 100 MHz
    );
    port (
        clk    : in  std_logic;
        rst    : in  std_logic; -- Synchronous active-high reset
        btn_in : in  std_logic; -- Asynchronous active-high external button
        pulse  : out std_logic  -- Single-cycle synchronous rising-edge pulse
    );
end entity button_debouncer;

architecture rtl of button_debouncer is
    constant MAX_COUNT : natural := DEBOUNCE_CYCLES - 1;

    signal btn_meta   : std_logic := '0';
    signal btn_sync   : std_logic := '0';
    signal btn_stable : std_logic := '0';
    signal btn_prev   : std_logic := '0';
    signal count_reg  : natural range 0 to MAX_COUNT := 0;
    signal pulse_reg  : std_logic := '0';

    attribute ASYNC_REG : string;
    attribute ASYNC_REG of btn_meta : signal is "TRUE";
    attribute ASYNC_REG of btn_sync : signal is "TRUE";
begin

    process (clk)
    begin
        if rising_edge(clk) then
            -- Two-stage synchroniser for external pushbutton input
            btn_meta <= btn_in;
            btn_sync <= btn_meta;

            if rst = '1' then
                btn_stable <= '0';
                btn_prev   <= '0';
                count_reg  <= 0;
                pulse_reg  <= '0';
            else
                -- Debounce filter: require input to stay changed for DEBOUNCE_CYCLES
                if btn_sync = btn_stable then
                    count_reg <= 0;
                else
                    if count_reg = MAX_COUNT then
                        btn_stable <= btn_sync;
                        count_reg  <= 0;
                    else
                        count_reg <= count_reg + 1;
                    end if;
                end if;

                -- Rising-edge one-shot pulse on debounced button state
                btn_prev <= btn_stable;
                if (btn_stable = '1') and (btn_prev = '0') then
                    pulse_reg <= '1';
                else
                    pulse_reg <= '0';
                end if;
            end if;
        end if;
    end process;

    pulse <= pulse_reg;

end architecture rtl;
