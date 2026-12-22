-- Divides two unsigned numbers, one bit of the result per clock.
--
-- This is long division as learned at school, only in binary: bring down the next
-- digit, and if the denominator fits, subtract it and write a 1, otherwise a 0.
--
-- The result is rounded down. Dividing by zero ends as well, but gives nonsense.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity divider is
  generic (
    NUMERATOR_BITS   : positive := 32;
    DENOMINATOR_BITS : positive := 18
  );
  port (
    clk         : in  std_logic;
    rst         : in  std_logic;
    start       : in  std_logic;  -- only while no division is running
    numerator   : in  unsigned(NUMERATOR_BITS - 1 downto 0);
    denominator : in  unsigned(DENOMINATOR_BITS - 1 downto 0);
    quotient    : out unsigned(NUMERATOR_BITS - 1 downto 0);  -- stays until the next start
    done        : out std_logic   -- one clock, NUMERATOR_BITS + 1 clocks after start
  );
end entity;

architecture rtl of divider is
  signal running   : std_logic := '0';
  signal count     : natural range 0 to NUMERATOR_BITS - 1 := 0;
  signal divide_by : unsigned(DENOMINATOR_BITS - 1 downto 0);
  signal remainder : unsigned(DENOMINATOR_BITS - 1 downto 0);
  -- Digits still to bring down leave at the top, result bits enter at the bottom.
  signal digits    : unsigned(NUMERATOR_BITS - 1 downto 0);

  signal brought_down, difference : unsigned(DENOMINATOR_BITS downto 0);
  signal fits : std_logic;
begin
  brought_down <= remainder & digits(digits'high);
  difference   <= brought_down - divide_by;
  -- The remainder is always smaller than the denominator, so the top bit of the
  -- difference is set exactly when the subtraction went below zero.
  fits <= not difference(difference'high);

  quotient <= digits;

  process (clk)
  begin
    if rising_edge(clk) then
      done <= '0';
      if running = '1' then
        digits    <= digits(digits'high - 1 downto 0) & fits;
        remainder <= difference(remainder'range) when fits = '1' else brought_down(remainder'range);
        if count = NUMERATOR_BITS - 1 then
          running <= '0';
          done    <= '1';
        else
          count <= count + 1;
        end if;
      elsif start = '1' then
        running   <= '1';
        count     <= 0;
        digits    <= numerator;
        divide_by <= denominator;
        remainder <= (others => '0');
      end if;

      if rst = '1' then
        running <= '0';
        done    <= '0';
      end if;
    end if;
  end process;
end architecture;
