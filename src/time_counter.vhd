--------------------------------------------------------------------------------
-- Module: time_counter
-- Description:
--   Fully synchronous 12-hour AM/PM HH:MM:SS BCD time counter operating on the
--   global 100 MHz clock domain.
--   - Advances by 1 second whenever `en_1hz` is asserted for 1 clock cycle.
--   - Counts 12:00:00 AM -> 12:59:59 AM -> 01:00:00 AM -> ... -> 11:59:59 AM
--     -> 12:00:00 PM -> ... -> 11:59:59 PM -> 12:00:00 AM.
--   - Supports single-cycle synchronous manual adjustments:
--       * `toggle_pm` : toggles AM <-> PM (BTNR)
--       * `adj_hour`  : increments hours +1 across 01..12 (BTNU)
--       * `adj_min`   : increments minutes +1 across 00..59 (BTNL)
--   - Synchronous active-high `rst` resets the clock to 12:00:00 AM.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity time_counter is
    port (
        clk        : in  std_logic;
        rst        : in  std_logic; -- Synchronous active-high reset (12:00:00 AM)
        en_1hz     : in  std_logic; -- 1-cycle synchronous enable pulse every 1 second
        adj_hour   : in  std_logic; -- 1-cycle synchronous pulse: increment hours (+1, 01..12)
        adj_min    : in  std_logic; -- 1-cycle synchronous pulse: increment minutes (+1, 00..59)
        toggle_pm  : in  std_logic; -- 1-cycle synchronous pulse: toggle AM/PM
        is_pm      : out std_logic; -- '0' = AM, '1' = PM
        hour_tens  : out unsigned(3 downto 0); -- 0..1
        hour_units : out unsigned(3 downto 0); -- 0..9 (01..12)
        min_tens   : out unsigned(3 downto 0); -- 0..5
        min_units  : out unsigned(3 downto 0); -- 0..9
        sec_tens   : out unsigned(3 downto 0); -- 0..5
        sec_units  : out unsigned(3 downto 0)  -- 0..9
    );
end entity time_counter;

architecture rtl of time_counter is
    -- Power-on / reset state: 12:00:00 AM
    signal is_pm_reg   : std_logic := '0';
    signal h_tens_reg  : unsigned(3 downto 0) := "0001";
    signal h_units_reg : unsigned(3 downto 0) := "0010";
    signal m_tens_reg  : unsigned(3 downto 0) := (others => '0');
    signal m_units_reg : unsigned(3 downto 0) := (others => '0');
    signal s_tens_reg  : unsigned(3 downto 0) := (others => '0');
    signal s_units_reg : unsigned(3 downto 0) := (others => '0');
begin

    process (clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                is_pm_reg   <= '0';
                h_tens_reg  <= "0001"; -- 12:00:00 AM
                h_units_reg <= "0010";
                m_tens_reg  <= (others => '0');
                m_units_reg <= (others => '0');
                s_tens_reg  <= (others => '0');
                s_units_reg <= (others => '0');
            elsif toggle_pm = '1' then
                -- Manual AM <-> PM toggle (BTNR)
                is_pm_reg <= not is_pm_reg;
            elsif adj_hour = '1' then
                -- Manual hour increment +1 across 01..12 (BTNU)
                if (h_tens_reg = 1) and (h_units_reg = 2) then
                    h_tens_reg  <= "0000";
                    h_units_reg <= "0001"; -- 12 -> 01
                elsif h_units_reg = 9 then
                    h_tens_reg  <= "0001";
                    h_units_reg <= "0000"; -- 09 -> 10
                else
                    h_units_reg <= h_units_reg + 1;
                end if;
            elsif adj_min = '1' then
                -- Manual minute increment +1 across 00..59 (BTNL)
                if m_units_reg = 9 then
                    m_units_reg <= (others => '0');
                    if m_tens_reg = 5 then
                        m_tens_reg <= (others => '0'); -- 59 -> 00
                    else
                        m_tens_reg <= m_tens_reg + 1;
                    end if;
                else
                    m_units_reg <= m_units_reg + 1;
                end if;
            elsif en_1hz = '1' then
                -- Normal 1 Hz timekeeping (seconds -> minutes -> 12-hour AM/PM)
                if s_units_reg = 9 then
                    s_units_reg <= (others => '0');

                    if s_tens_reg = 5 then
                        s_tens_reg <= (others => '0');

                        if m_units_reg = 9 then
                            m_units_reg <= (others => '0');

                            if m_tens_reg = 5 then
                                m_tens_reg <= (others => '0');

                                -- 12-hour rollover with automatic AM/PM flip at 11:59:59 -> 12:00:00
                                if (h_tens_reg = 1) and (h_units_reg = 1) then
                                    h_tens_reg  <= "0001";
                                    h_units_reg <= "0010"; -- 11:59:59 -> 12:00:00
                                    is_pm_reg   <= not is_pm_reg;
                                elsif (h_tens_reg = 1) and (h_units_reg = 2) then
                                    h_tens_reg  <= "0000";
                                    h_units_reg <= "0001"; -- 12:59:59 -> 01:00:00
                                elsif h_units_reg = 9 then
                                    h_tens_reg  <= "0001";
                                    h_units_reg <= "0000"; -- 09:59:59 -> 10:00:00
                                else
                                    h_units_reg <= h_units_reg + 1;
                                end if;
                            else
                                m_tens_reg <= m_tens_reg + 1;
                            end if;
                        else
                            m_units_reg <= m_units_reg + 1;
                        end if;
                    else
                        s_tens_reg <= s_tens_reg + 1;
                    end if;
                else
                    s_units_reg <= s_units_reg + 1;
                end if;
            end if;
        end if;
    end process;

    is_pm      <= is_pm_reg;
    hour_tens  <= h_tens_reg;
    hour_units <= h_units_reg;
    min_tens   <= m_tens_reg;
    min_units  <= m_units_reg;
    sec_tens   <= s_tens_reg;
    sec_units  <= s_units_reg;

end architecture rtl;
