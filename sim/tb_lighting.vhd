-- Lights the triangles of vectors.txt (normal, colour, lit) and writes their colours.
-- tb_lighting.py makes the list and compares with Python.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
use work.trixel_pkg.all;
use work.tb_pkg.all;

entity tb_lighting is
end entity;

architecture sim of tb_lighting is
  signal clk    : std_logic := '0';
  signal rst    : std_logic := '1';
  signal start, lit : std_logic := '0';
  signal normal : rotated_t := (others => (others => '0'));
  signal color  : color_t := x"000";
  signal shaded : color_t;
  signal done   : std_logic;
begin
  clk <= not clk after CLK_PERIOD / 2;

  dut : entity work.lighting
    port map (clk => clk, rst => rst, start => start, lit => lit, normal => normal,
              color => color, shaded => shaded, done => done);

  stimulus : process
    file vectors : text open read_mode is "vectors.txt";
    file results : text open write_mode is "results.txt";
    variable row : line;
    variable x, y, z, c, l : integer;
    variable clocks : natural;

    procedure tick is
    begin
      wait until rising_edge(clk);
      wait for 1 ns;
    end procedure;
  begin
    tick;
    rst <= '0';
    while not endfile(vectors) loop
      readline(vectors, row);
      read(row, x);
      read(row, y);
      read(row, z);
      read(row, c);
      read(row, l);
      normal <= (to_signed(x, 18), to_signed(y, 18), to_signed(z, 18));
      color  <= std_logic_vector(to_unsigned(c, 12));
      lit    <= '1' when l = 1 else '0';
      start  <= '1';
      clocks := 0;
      loop
        tick;
        start  <= '0';
        clocks := clocks + 1;
        exit when done = '1';
        check(clocks < 20, "the colour is never done");
      end loop;
      write(row, to_integer(unsigned(shaded)));
      writeline(results, row);
      tick;
      check(done = '0', "done lasts one clock");
    end loop;

    -- A reset stops what is going on.
    start <= '1';
    tick;
    start <= '0';
    rst   <= '1';
    tick;
    rst   <= '0';
    for i in 1 to 10 loop
      tick;
      check(done = '0', "no done after a reset");
    end loop;
    finish_test;
  end process;
end architecture;
