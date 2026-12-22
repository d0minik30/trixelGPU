-- Builds a matrix for every pair of angles in angles.txt and writes the results.
-- tb_rot_matrix.py makes the list and compares with Python.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
use work.trixel_pkg.all;
use work.tb_pkg.all;

entity tb_rot_matrix is
end entity;

architecture sim of tb_rot_matrix is
  signal clk   : std_logic := '0';
  signal rst   : std_logic := '1';
  signal start : std_logic := '0';
  signal done  : std_logic;
  signal pitch, yaw : angle_t := (others => '0');
  signal matrix : matrix_t;
begin
  clk <= not clk after CLK_PERIOD / 2;

  dut : entity work.rot_matrix
    port map (clk => clk, rst => rst, start => start, pitch => pitch, yaw => yaw,
              matrix => matrix, done => done);

  stimulus : process
    file angles  : text open read_mode is "angles.txt";
    file results : text open write_mode is "results.txt";
    variable row : line;
    variable a, b : integer;
    variable clocks : natural;

    procedure tick is
    begin
      wait until rising_edge(clk);
      wait for 1 ns;
    end procedure;
  begin
    tick;
    rst <= '0';
    while not endfile(angles) loop
      readline(angles, row);
      read(row, a);
      read(row, b);
      pitch  <= to_unsigned(a, 16);
      yaw    <= to_unsigned(b, 16);
      start  <= '1';
      clocks := 0;
      loop
        tick;
        start  <= '0';
        pitch  <= x"5555";  -- only has to be valid together with start
        yaw    <= x"3333";
        clocks := clocks + 1;
        exit when done = '1';
        check(clocks < 50, "the matrix is never done");
      end loop;
      -- The result has to stay for the whole frame.
      for i in 1 to 10 loop
        tick;
        check(done = '0', "done lasts one clock");
      end loop;
      for i in matrix'range loop
        write(row, integer'image(to_integer(matrix(i).x)) & " " & integer'image(to_integer(matrix(i).y))
              & " " & integer'image(to_integer(matrix(i).z)) & " ");
      end loop;
      writeline(results, row);
    end loop;
    finish_test;
  end process;
end architecture;
