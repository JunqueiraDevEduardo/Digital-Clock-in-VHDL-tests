--------------------------------------------------------------------------------
-- Module: time_counter
-- Description:
--   Fully synchronous 24-hour HH:MM:SS BCD time counter operating on the global
--   100 MHz clock domain. Advances by one second whenever `en_1hz` is asserted
--   for one clock cycle. Counts from 00:00:00 to 23:59:59 and wraps cleanly.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity time_counter is
    port (
        clk        : in  std_logic;
        rst        : in  std_logic; -- Synchronous active-high reset (resets to 00:00:00)
        en_1hz     : in  std_logic; -- 1-cycle synchronous enable pulse every 1 second
        hour_tens  : out unsigned(3 downto 0); -- 0..2
        hour_units : out unsigned(3 downto 0); -- 0..9 (max 3 when hour_tens = 2)
        min_tens   : out unsigned(3 downto 0); -- 0..5
        min_units  : out unsigned(3 downto 0); -- 0..9
        sec_tens   : out unsigned(3 downto 0); -- 0..5
        sec_units  : out unsigned(3 downto 0)  -- 0..9
    );
end entity time_counter;

architecture rtl of time_counter is
    signal h_tens_reg  : unsigned(3 downto 0) := (others => '0');
    signal h_units_reg : unsigned(3 downto 0) := (others => '0');
    signal m_tens_reg  : unsigned(3 downto 0) := (others => '0');
    signal m_units_reg : unsigned(3 downto 0) := (others => '0');
    signal s_tens_reg  : unsigned(3 downto 0) := (others => '0');
    signal s_units_reg : unsigned(3 downto 0) := (others => '0');
begin

    process (clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                h_tens_reg  <= (others => '0');
                h_units_reg <= (others => '0');
                m_tens_reg  <= (others => '0');
                m_units_reg <= (others => '0');
                s_tens_reg  <= (others => '0');
                s_units_reg <= (others => '0');
            elsif en_1hz = '1' then
                -- Seconds units (0..9)
                if s_units_reg = 9 then
                    s_units_reg <= (others => '0');

                    -- Seconds tens (0..5)
                    if s_tens_reg = 5 then
                        s_tens_reg <= (others => '0');

                        -- Minutes units (0..9)
                        if m_units_reg = 9 then
                            m_units_reg <= (others => '0');

                            -- Minutes tens (0..5)
                            if m_tens_reg = 5 then
                                m_tens_reg <= (others => '0');

                                -- Hours (00..23)
                                if (h_tens_reg = 2) and (h_units_reg = 3) then
                                    h_tens_reg  <= (others => '0');
                                    h_units_reg <= (others => '0');
                                elsif h_units_reg = 9 then
                                    h_units_reg <= (others => '0');
                                    h_tens_reg  <= h_tens_reg + 1;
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

    hour_tens  <= h_tens_reg;
    hour_units <= h_units_reg;
    min_tens   <= m_tens_reg;
    min_units  <= m_units_reg;
    sec_tens   <= s_tens_reg;
    sec_units  <= s_units_reg;

end architecture rtl;
