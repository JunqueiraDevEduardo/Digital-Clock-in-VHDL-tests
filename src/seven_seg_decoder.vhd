--------------------------------------------------------------------------------
-- Module: seven_seg_decoder
-- Description:
--   Synchronous BCD-to-7-segment decoder clocked by the global 100 MHz clock.
--   Outputs active-low segments `seg(6 downto 0)` = "gfedcba" ('0' = ON).
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity seven_seg_decoder is
    port (
        clk : in  std_logic;
        rst : in  std_logic;              -- Synchronous active-high reset
        bcd : in  unsigned(3 downto 0);   -- BCD digit (0..9)
        seg : out std_logic_vector(6 downto 0) -- Active-low g..a
    );
end entity seven_seg_decoder;

architecture rtl of seven_seg_decoder is
    signal seg_reg : std_logic_vector(6 downto 0) := (others => '1');
begin

    process (clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                seg_reg <= "1111111"; -- All segments off during reset
            else
                case bcd is
                    --               gfedcba (active-low: '0' = lit)
                    when "0000" => seg_reg <= "1000000"; -- 0
                    when "0001" => seg_reg <= "1111001"; -- 1
                    when "0010" => seg_reg <= "0100100"; -- 2
                    when "0011" => seg_reg <= "0110000"; -- 3
                    when "0100" => seg_reg <= "0011001"; -- 4
                    when "0101" => seg_reg <= "0010010"; -- 5
                    when "0110" => seg_reg <= "0000010"; -- 6
                    when "0111" => seg_reg <= "1111000"; -- 7
                    when "1000" => seg_reg <= "0000000"; -- 8
                    when "1001" => seg_reg <= "0010000"; -- 9
                    when others => seg_reg <= "1111111"; -- Blank for invalid BCD
                end case;
            end if;
        end if;
    end process;

    seg <= seg_reg;

end architecture rtl;
