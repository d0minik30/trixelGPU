-- Lets a testbench save a frame as an image file.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
use work.trixel_pkg.all;

package image_pkg is
  -- Pixels row by row, starting at the top left: index = y * width + x.
  type image_t is array (natural range <>) of color_t;

  -- Writes a text PPM file, a very simple image format. The values are the raw
  -- 4-bit ones (0..15), so nothing is lost. Python turns it into a PNG.
  procedure save_ppm(file_name : string; image : image_t; width : positive);
end package;

package body image_pkg is
  procedure save_ppm(file_name : string; image : image_t; width : positive) is
    constant HEIGHT : positive := image'length / width;
    alias pixels : image_t(0 to image'length - 1) is image;
    file ppm : text open write_mode is file_name;
    variable row : line;
    variable pixel : color_t;
  begin
    assert HEIGHT * width = image'length
      report "save_ppm: the image is not a whole number of rows" severity failure;
    write(row, "P3 " & integer'image(width) & " " & integer'image(HEIGHT) & " 15");
    writeline(ppm, row);
    for y in 0 to HEIGHT - 1 loop
      for x in 0 to width - 1 loop
        pixel := pixels(y * width + x);
        write(row, integer'image(to_integer(unsigned(pixel(11 downto 8)))) & " "
                 & integer'image(to_integer(unsigned(pixel(7 downto 4)))) & " "
                 & integer'image(to_integer(unsigned(pixel(3 downto 0)))) & " ");
      end loop;
      writeline(ppm, row);
    end loop;
  end procedure;
end package body;
