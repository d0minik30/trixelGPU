-- Turns a push button into one clean pulse per press.
--
-- The contacts of a button bounce: for some milliseconds they open and close many
-- times. So a change only counts after the button has not moved for 10 ms.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity debounce is
  generic (
    STABLE : positive := 1_000_000  -- clocks, 10 ms
  );
  port (
    clk     : in  std_logic;
    rst     : in  std_logic;
    button  : in  std_logic;  -- straight from the pin
    pressed : out std_logic   -- one clock for every press
  );
end entity;

architecture rtl of debounce is
  -- The button is not in step with the clock, so it passes two registers first.
  signal first, sync : std_logic := '0';
  attribute ASYNC_REG : string;
  attribute ASYNC_REG of first, sync : signal is "TRUE";

  signal level : std_logic := '0';                       -- the button without bouncing
  signal quiet : natural range 0 to STABLE - 1 := 0;     -- clocks it has been different
begin
  process (clk)
  begin
    if rising_edge(clk) then
      first   <= button;
      sync    <= first;
      pressed <= '0';

      if sync = level then
        quiet <= 0;
      elsif quiet < STABLE - 1 then
        quiet <= quiet + 1;
      else
        quiet   <= 0;
        level   <= sync;
        pressed <= sync;
      end if;

      if rst = '1' then
        quiet   <= 0;
        level   <= '0';
        pressed <= '0';
      end if;
    end if;
  end process;
end architecture;
