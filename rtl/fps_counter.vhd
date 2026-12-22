-- Counts how many new pictures reach the screen in one second.
--
-- It counts in decimal from the start, one digit for the tens and one for the ones.
-- So no division is needed to show the number.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.trixel_pkg.all;

entity fps_counter is
  generic (
    SECOND : positive := 100_000_000  -- clocks
  );
  port (
    clk         : in  std_logic;
    rst         : in  std_logic;
    new_picture : in  std_logic;  -- one clock for every picture
    tens        : out digit_t;    -- the result of the last full second, 99 at most
    ones        : out digit_t
  );
end entity;

architecture rtl of fps_counter is
  signal clocks : natural range 0 to SECOND - 1 := 0;
  signal count_tens, count_ones : digit_t := x"0";
begin
  process (clk)
  begin
    if rising_edge(clk) then
      if clocks = SECOND - 1 then
        clocks     <= 0;
        tens       <= count_tens;
        ones       <= count_ones;
        count_tens <= x"0";
        count_ones <= x"1" when new_picture = '1' else x"0";
      else
        clocks <= clocks + 1;
        if new_picture = '1' then
          if count_ones < 9 then
            count_ones <= count_ones + 1;
          elsif count_tens < 9 then
            count_ones <= x"0";
            count_tens <= count_tens + 1;
          end if;
        end if;
      end if;

      if rst = '1' then
        clocks     <= 0;
        count_tens <= x"0";
        count_ones <= x"0";
        tens       <= x"0";
        ones       <= x"0";
      end if;
    end if;
  end process;
end architecture;
