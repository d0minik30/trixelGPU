-- Scans the text pixel by pixel, for all numbers from 0 to 99, and saves two images.
-- tb_text_overlay.py compares them with Python.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.trixel_pkg.all;
use work.tb_pkg.all;
use work.image_pkg.all;

entity tb_text_overlay is
end entity;

architecture sim of tb_text_overlay is
  signal clk  : std_logic := '0';
  signal x    : pixel_x_t := (others => '0');
  signal y    : pixel_y_t := (others => '0');
  signal tens, ones : digit_t := (others => '0');
  signal text_on : std_logic;
begin
  clk <= not clk after CLK_PERIOD / 2;

  dut : entity work.text_overlay
    port map (clk => clk, x => x, y => y, tens => tens, ones => ones, text_on => text_on);

  stimulus : process
    constant FIELD_W : positive := 64;
    constant FIELD_H : positive := 24;
    variable numbers : image_t(0 to 100 * FIELD_W * FIELD_H - 1);
    variable screen  : image_t(0 to SCREEN_PIXELS - 1);
    variable color   : color_t;

    procedure look_at(column, row : natural) is
    begin
      x <= to_unsigned(column, x'length);
      y <= to_unsigned(row, y'length);
      wait until rising_edge(clk);
      wait for 1 ns;
      color := x"FFF" when text_on = '1' else x"000";
    end procedure;
  begin
    for number in 0 to 99 loop
      tens <= to_unsigned(number / 10, 4);
      ones <= to_unsigned(number mod 10, 4);
      for row in 0 to FIELD_H - 1 loop
        for column in 0 to FIELD_W - 1 loop
          look_at(column, row);
          numbers(((number / 10 * FIELD_H + row) * 10 + number mod 10) * FIELD_W + column) := color;
        end loop;
      end loop;
    end loop;
    save_ppm("numbers.ppm", numbers, 10 * FIELD_W);

    tens <= to_unsigned(6, 4);
    ones <= to_unsigned(0, 4);
    for row in 0 to SCREEN_H - 1 loop
      for column in 0 to SCREEN_W - 1 loop
        look_at(column, row);
        screen(row * SCREEN_W + column) := color;
      end loop;
    end loop;
    save_ppm("screen.ppm", screen, SCREEN_W);
    finish_test;
  end process;
end architecture;
