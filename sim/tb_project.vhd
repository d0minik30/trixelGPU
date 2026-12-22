-- Projects the points of points.txt and writes the results. tb_project.py makes the
-- list and compares with Python.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
use work.trixel_pkg.all;
use work.tb_pkg.all;

entity tb_project is
end entity;

architecture sim of tb_project is
  signal clk    : std_logic := '0';
  signal rst    : std_logic := '1';
  signal start  : std_logic := '0';
  signal point  : rotated_t := (others => (others => '0'));
  signal result : projected_t;
  signal done   : std_logic;
begin
  clk <= not clk after CLK_PERIOD / 2;

  dut : entity work.project
    port map (clk => clk, rst => rst, start => start, point => point, result => result, done => done);

  stimulus : process
    file points  : text open read_mode is "points.txt";
    file results : text open write_mode is "results.txt";
    variable row : line;
    variable a, b, c : integer;
    variable clocks : natural;

    procedure tick is
    begin
      wait until rising_edge(clk);
      wait for 1 ns;
    end procedure;
  begin
    tick;
    rst <= '0';
    while not endfile(points) loop
      readline(points, row);
      read(row, a);
      read(row, b);
      read(row, c);
      point  <= (x => to_signed(a, 18), y => to_signed(b, 18), z => to_signed(c, 18));
      start  <= '1';
      clocks := 0;
      loop
        tick;
        start  <= '0';
        point  <= (others => 18x"15555");  -- only has to be valid together with start
        clocks := clocks + 1;
        exit when done = '1';
        check(clocks < 50, "the point is never done");
      end loop;
      if result.too_close = '1' then
        write(row, string'("1"));
      else
        write(row, "0 " & integer'image(to_integer(result.at.x)) & " "
              & integer'image(to_integer(result.at.y)) & " " & integer'image(to_integer(result.depth)));
      end if;
      writeline(results, row);
    end loop;
    finish_test;
  end process;
end architecture;
