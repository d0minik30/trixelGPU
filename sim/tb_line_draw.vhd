-- Draws the lines listed in lines.txt and writes every pixel to pixels.txt.
-- tb_line_draw.py makes the list and compares the pixels with Python.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
use work.trixel_pkg.all;
use work.tb_pkg.all;

entity tb_line_draw is
end entity;

architecture sim of tb_line_draw is
  signal clk    : std_logic := '0';
  signal rst    : std_logic := '1';
  signal start  : std_logic := '0';
  signal x0, y0, x1, y1 : signed(11 downto 0) := (others => '0');
  signal valid, done : std_logic;
  signal x : pixel_x_t;
  signal y : pixel_y_t;
begin
  clk <= not clk after CLK_PERIOD / 2;

  dut : entity work.line_draw
    port map (clk => clk, rst => rst, start => start, x0 => x0, y0 => y0, x1 => x1, y1 => y1,
              valid => valid, x => x, y => y, done => done);

  stimulus : process
    file lines  : text open read_mode is "lines.txt";
    file pixels : text open write_mode is "pixels.txt";
    variable row : line;
    variable a, b, c, d : integer;
    variable clocks : natural;

    procedure tick is
    begin
      wait until rising_edge(clk);
      wait for 1 ns;
    end procedure;
  begin
    tick;
    rst <= '0';
    while not endfile(lines) loop
      readline(lines, row);
      read(row, a); read(row, b); read(row, c); read(row, d);
      -- Each line starts in the very clock in which the last one reported done.
      x0 <= to_signed(a, 12); y0 <= to_signed(b, 12);
      x1 <= to_signed(c, 12); y1 <= to_signed(d, 12);
      start  <= '1';
      clocks := 0;
      loop
        tick;
        start <= '0';
        -- The inputs only have to be valid together with start.
        x0 <= (others => '1'); y0 <= (others => '1');
        x1 <= (others => '0'); y1 <= (others => '0');
        if valid = '1' then
          write(row, integer'image(to_integer(x)) & " " & integer'image(to_integer(y)));
          writeline(pixels, row);  -- one pixel per line: long lines are very slow
        end if;
        exit when done = '1';
        clocks := clocks + 1;
        check(clocks < 5000, "the line never ends");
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
