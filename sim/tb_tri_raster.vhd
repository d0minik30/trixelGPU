-- Fills the triangles whose setup values are in setups.txt and writes the pixels.
-- tb_tri_raster.py makes the list and compares the pixels with Python.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
use work.trixel_pkg.all;
use work.tb_pkg.all;

entity tb_tri_raster is
end entity;

architecture sim of tb_tri_raster is
  signal clk   : std_logic := '0';
  signal rst   : std_logic := '1';
  signal start : std_logic := '0';
  signal setup : setup_t;
  signal plane : depth_plane_t;
  signal valid, done : std_logic;
  signal x : pixel_x_t;
  signal y : pixel_y_t;
  signal depth : depth_t;
begin
  clk <= not clk after CLK_PERIOD / 2;

  dut : entity work.tri_raster
    port map (clk => clk, rst => rst, start => start, setup => setup, plane => plane,
              valid => valid, x => x, y => y, depth => depth, done => done);

  stimulus : process
    file setups : text open read_mode is "setups.txt";
    file pixels : text open write_mode is "pixels.txt";
    variable row : line;
    variable s : setup_t;
    variable a, b, c, d, clocks : integer;
    variable value : std_logic_vector(35 downto 0);
    variable step_x, step_y : std_logic_vector(23 downto 0);
    variable d0, d1, d2 : std_logic_vector(27 downto 0);

    procedure tick is
    begin
      wait until rising_edge(clk);
      wait for 1 ns;
    end procedure;
  begin
    tick;
    rst <= '0';
    while not endfile(setups) loop
      readline(setups, row);
      read(row, a); read(row, b); read(row, c); read(row, d);
      s.x0 := to_unsigned(a, 9); s.x1 := to_unsigned(b, 9);
      s.y0 := to_unsigned(c, 8); s.y1 := to_unsigned(d, 8);
      for i in 0 to 2 loop
        hread(row, value); hread(row, step_x); hread(row, step_y);
        s.edges(i) := (value => signed(value), step_x => signed(step_x(20 downto 0)),
                       step_y => signed(step_y(20 downto 0)));
      end loop;
      hread(row, d0); hread(row, d1); hread(row, d2);
      plane  <= (value => unsigned(d0), step_x => unsigned(d1), step_y => unsigned(d2));
      setup  <= s;
      start  <= '1';
      clocks := 0;
      loop
        tick;
        start  <= '0';
        clocks := clocks + 1;
        if valid = '1' then
          write(row, integer'image(to_integer(x)) & " " & integer'image(to_integer(y))
                & " " & integer'image(to_integer(depth)));
          writeline(pixels, row);  -- one pixel per line: long lines are very slow
        end if;
        exit when done = '1';
        check(clocks <= SCREEN_PIXELS, "the triangle never ends");
      end loop;
      -- One clock to start, then exactly one clock per pixel of the bounding box
      check_equal(clocks, 1 + (b - a + 1) * (d - c + 1), "clocks for one triangle");
      write(row, string'("end"));
      writeline(pixels, row);
    end loop;

    for i in 1 to 20 loop
      tick;
      check(valid = '0' and done = '0', "quiet when there is nothing to fill");
    end loop;
    finish_test;
  end process;
end architecture;
