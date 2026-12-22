-- Draws the triangles of triangles.txt, filled or as wireframe, one directly after
-- the other. tb_tri_draw.py makes the list and compares the pixels with Python.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
use work.trixel_pkg.all;
use work.tb_pkg.all;

entity tb_tri_draw is
end entity;

architecture sim of tb_tri_draw is
  constant NOWHERE : corners_t := (others => (x => x"5555", y => x"AAAA"));
  signal clk       : std_logic := '0';
  signal rst       : std_logic := '1';
  signal start     : std_logic := '0';
  signal wireframe : std_logic := '0';
  signal corners   : corners_t := NOWHERE;
  signal depths    : depths_t := (others => x"0000");
  signal valid, done : std_logic;
  signal x : pixel_x_t;
  signal y : pixel_y_t;
  signal depth : depth_t;
begin
  clk <= not clk after CLK_PERIOD / 2;

  dut : entity work.tri_draw
    port map (clk => clk, rst => rst, start => start, wireframe => wireframe,
              corners => corners, depths => depths, valid => valid, x => x, y => y,
              depth => depth, done => done);

  stimulus : process
    file triangles : text open read_mode is "triangles.txt";
    file pixels    : text open write_mode is "pixels.txt";
    variable row : line;
    variable wire, a, b, clocks : integer;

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
      read(row, wire);
      wireframe <= '1' when wire = 1 else '0';
      for i in 0 to 2 loop
        read(row, a);
        read(row, b);
        corners(i) <= (x => to_signed(a, 16), y => to_signed(b, 16));
      end loop;
      for i in 0 to 2 loop
        read(row, a);
        depths(i) <= to_unsigned(a, 16);
      end loop;
      start  <= '1';
      clocks := 0;
      loop
        tick;
        -- The inputs only have to be valid together with start.
        start     <= '0';
        corners   <= NOWHERE;
        depths    <= (others => x"0000");
        wireframe <= not wireframe;
        if valid = '1' then
          write(row, integer'image(to_integer(x)) & " " & integer'image(to_integer(y))
                & " " & integer'image(to_integer(depth)));
          writeline(pixels, row);
        end if;
        exit when done = '1';
        clocks := clocks + 1;
        check(clocks < 80000, "the triangle never ends");
      end loop;
      write(row, string'("end"));
      writeline(pixels, row);
    end loop;

    for i in 1 to 20 loop
      tick;
      check(valid = '0' and done = '0', "quiet when there is nothing to draw");
    end loop;
    finish_test;
  end process;
end architecture;
