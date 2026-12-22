-- Prepares the depth of the triangles in triangles.txt and writes the results.
-- tb_depth_setup.py makes the list and compares with Python.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
use work.trixel_pkg.all;
use work.tb_pkg.all;

entity tb_depth_setup is
end entity;

architecture sim of tb_depth_setup is
  signal clk     : std_logic := '0';
  signal rst     : std_logic := '1';
  signal start   : std_logic := '0';
  signal corners : corners_t;
  signal depths  : depths_t;
  signal x0      : pixel_x_t;
  signal y0      : pixel_y_t;
  signal double_area : signed(35 downto 0) := to_signed(1, 36);
  signal plane   : depth_plane_t;
  signal done    : std_logic;
begin
  clk <= not clk after CLK_PERIOD / 2;

  dut : entity work.depth_setup
    port map (clk => clk, rst => rst, start => start, corners => corners, depths => depths,
              x0 => x0, y0 => y0, double_area => double_area, plane => plane, done => done);

  stimulus : process
    file triangles : text open read_mode is "triangles.txt";
    file results   : text open write_mode is "results.txt";
    variable row : line;
    variable a, b : integer;
    variable area : std_logic_vector(35 downto 0);
    variable clocks : natural;

    procedure tick is
    begin
      wait until rising_edge(clk);
      wait for 1 ns;
    end procedure;
  begin
    tick;
    rst <= '0';
    while not endfile(triangles) loop
      readline(triangles, row);
      for i in 0 to 2 loop
        read(row, a);
        read(row, b);
        corners(i) <= (x => to_signed(a, 16), y => to_signed(b, 16));
      end loop;
      for i in 0 to 2 loop
        read(row, a);
        depths(i) <= to_unsigned(a, 16);
      end loop;
      read(row, a);
      read(row, b);
      x0 <= to_unsigned(a, x0'length);
      y0 <= to_unsigned(b, y0'length);
      hread(row, area);
      double_area <= signed(area);

      start  <= '1';
      clocks := 0;
      loop
        tick;
        start  <= '0';
        clocks := clocks + 1;
        exit when done = '1';
        check(clocks < 200, "the depth is never ready");
      end loop;
      write(row, to_hstring(plane.value) & " " & to_hstring(plane.step_x) & " " & to_hstring(plane.step_y));
      writeline(results, row);
    end loop;
    finish_test;
  end process;
end architecture;
