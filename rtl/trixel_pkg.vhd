-- Constants and types shared by the whole design.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

package trixel_pkg is
  -- Number of address bits needed for 'depth' memory locations.
  function addr_bits(depth : positive) return positive;

  -- The picture we render. VGA shows every pixel twice in both directions.
  constant SCREEN_W : positive := 320;
  constant SCREEN_H : positive := 240;
  constant SCREEN_PIXELS : positive := SCREEN_W * SCREEN_H;

  -- Position of a pixel on the screen
  subtype pixel_x_t is unsigned(addr_bits(SCREEN_W) - 1 downto 0);
  subtype pixel_y_t is unsigned(addr_bits(SCREEN_H) - 1 downto 0);

  -- Pixel (x, y) is stored at address y * SCREEN_W + x.
  subtype pixel_addr_t is unsigned(addr_bits(SCREEN_PIXELS) - 1 downto 0);
  -- Red in bits 11..8, green in 7..4, blue in 3..0.
  subtype color_t is std_logic_vector(11 downto 0);
end package;

package body trixel_pkg is
  function addr_bits(depth : positive) return positive is
    variable bits : positive := 1;
  begin
    while 2 ** bits < depth loop
      bits := bits + 1;
    end loop;
    return bits;
  end function;
end package body;
