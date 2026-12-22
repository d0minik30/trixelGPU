-- Runs the divisions of divisions.txt and writes the results. tb_divider.py makes the
-- list and compares with Python, for a small size and both sizes used in the design.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
use work.tb_pkg.all;

entity tb_divider is
  generic (
    NUMERATOR_BITS   : positive := 8;
    DENOMINATOR_BITS : positive := 5
  );
end entity;

architecture sim of tb_divider is
  signal clk   : std_logic := '0';
  signal rst   : std_logic := '1';
  signal start : std_logic := '0';
  signal numerator   : unsigned(NUMERATOR_BITS - 1 downto 0) := (others => '0');
  signal denominator : unsigned(DENOMINATOR_BITS - 1 downto 0) := (others => '0');
  signal quotient    : unsigned(NUMERATOR_BITS - 1 downto 0);
  signal done : std_logic;
begin
  clk <= not clk after CLK_PERIOD / 2;

  dut : entity work.divider
    generic map (NUMERATOR_BITS => NUMERATOR_BITS, DENOMINATOR_BITS => DENOMINATOR_BITS)
    port map (clk => clk, rst => rst, start => start, numerator => numerator,
              denominator => denominator, quotient => quotient, done => done);

  stimulus : process
    file divisions : text open read_mode is "divisions.txt";
    file results   : text open write_mode is "results.txt";
    variable row : line;
    variable a : std_logic_vector(numerator'range);
    variable b : std_logic_vector(denominator'range);
    variable clocks : natural;

    procedure tick is
    begin
      wait until rising_edge(clk);
      wait for 1 ns;
    end procedure;
  begin
    tick;
    rst <= '0';
    tick;
    check(done = '0', "quiet before the first start");
    while not endfile(divisions) loop
      readline(divisions, row);
      read(row, a);
      read(row, b);
      numerator   <= unsigned(a);
      denominator <= unsigned(b);
      start  <= '1';
      clocks := 0;
      loop
        tick;
        start       <= '0';
        numerator   <= not numerator;  -- only have to be valid together with start
        denominator <= not denominator;
        clocks      := clocks + 1;
        exit when done = '1';
        check(clocks < 100, "the division never ends");
      end loop;
      check_equal(clocks, NUMERATOR_BITS + 1, "clocks for one division");
      write(row, std_logic_vector(quotient));
      writeline(results, row);
      if clocks mod 2 = 0 then  -- some directly after each other, some with a pause
        tick;
        check(done = '0', "done lasts one clock");
      end if;
    end loop;
    finish_test;
  end process;
end architecture;
