-- Turns the vectors of vectors.txt, each with its own matrix, and writes the results.
-- tb_vec_rotate.py makes the list and compares with Python.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
use work.trixel_pkg.all;
use work.tb_pkg.all;

entity tb_vec_rotate is
end entity;

architecture sim of tb_vec_rotate is
  signal clk    : std_logic := '0';
  signal rst    : std_logic := '1';
  signal start  : std_logic := '0';
  signal matrix : matrix_t;
  signal vector : vector_t;
  signal result : rotated_t;
  signal done   : std_logic;
begin
  clk <= not clk after CLK_PERIOD / 2;

  dut : entity work.vec_rotate
    port map (clk => clk, rst => rst, start => start, matrix => matrix, vector => vector,
              result => result, done => done);

  stimulus : process
    file vectors : text open read_mode is "vectors.txt";
    file results : text open write_mode is "results.txt";
    variable row : line;
    variable clocks : natural;

    procedure tick is
    begin
      wait until rising_edge(clk);
      wait for 1 ns;
    end procedure;

    impure function next_vector return vector_t is
      variable a, b, c : integer;
    begin
      read(row, a);
      read(row, b);
      read(row, c);
      return (x => to_signed(a, 16), y => to_signed(b, 16), z => to_signed(c, 16));
    end function;
  begin
    tick;
    rst <= '0';
    while not endfile(vectors) loop
      readline(vectors, row);
      for i in 0 to 2 loop
        matrix(i) <= next_vector;
      end loop;
      vector <= next_vector;
      start  <= '1';
      clocks := 0;
      loop
        tick;
        start  <= '0';
        vector <= (others => x"5555");  -- only has to be valid together with start
        clocks := clocks + 1;
        exit when done = '1';
        check(clocks < 50, "the vector is never done");
      end loop;
      write(row, integer'image(to_integer(result.x)) & " " & integer'image(to_integer(result.y))
            & " " & integer'image(to_integer(result.z)));
      writeline(results, row);
    end loop;
    finish_test;
  end process;
end architecture;
