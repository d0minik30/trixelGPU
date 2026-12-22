-- Constants and types shared by the whole design.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.util_pkg.all;

package trixel_pkg is
  -- The picture we render. VGA shows every pixel twice in both directions.
  constant SCREEN_W : positive := 320;
  constant SCREEN_H : positive := 240;
  constant SCREEN_PIXELS : positive := SCREEN_W * SCREEN_H;

  -- Position of a pixel on the screen
  subtype pixel_x_t is unsigned(addr_bits(SCREEN_W) - 1 downto 0);
  subtype pixel_y_t is unsigned(addr_bits(SCREEN_H) - 1 downto 0);

  -- Pixel (x, y) is stored at address y * SCREEN_W + x.
  subtype pixel_addr_t is unsigned(addr_bits(SCREEN_PIXELS) - 1 downto 0);
  function pixel_address(x : pixel_x_t; y : pixel_y_t) return pixel_addr_t;

  -- Red in bits 11..8, green in 7..4, blue in 3..0.
  subtype color_t is std_logic_vector(11 downto 0);

  -- 65,536 is a full turn, so the angle wraps around by itself.
  subtype angle_t is unsigned(15 downto 0);

  -- A point or direction of the model: signed Q2.14, so 16384 means 1.0.
  -- Axes: x to the right, y up, z towards the viewer.
  type vector_t is record
    x, y, z : signed(15 downto 0);
  end record;
  type matrix_t is array (0 to 2) of vector_t;  -- three rows

  -- The same after turning the model. Q4.14, because a corner may now be farther out.
  type rotated_t is record
    x, y, z : signed(17 downto 0);
  end record;

  -- A position on the screen in 1/16 pixels: signed Q12.4. The centre of pixel
  -- (x, y) is at (16x + 8, 16y + 8). Positions may lie off the screen.
  subtype screen_t is signed(15 downto 0);
  type point_t is record
    x, y : screen_t;
  end record;
  type corners_t is array (0 to 2) of point_t;

  -- How near something is: a multiple of 1 / distance. 0 means nothing is there.
  subtype depth_t is unsigned(15 downto 0);
  type depths_t is array (0 to 2) of depth_t;

  -- A vertex after projecting it onto the screen
  type projected_t is record
    at        : point_t;
    depth     : depth_t;
    too_close : std_logic;  -- to the camera, or even behind it: cannot be drawn
  end record;

  -- One side of a triangle. 'value' says on which side of it a pixel centre lies:
  -- zero or more is inside. Stepping one pixel to the right or down only adds
  -- a constant. All in Q.8, because two Q.4 numbers are multiplied.
  type edge_t is record
    value  : signed(35 downto 0);  -- at the first pixel of the bounding box
    step_x : signed(20 downto 0);
    step_y : signed(20 downto 0);
  end record;
  type edges_t is array (0 to 2) of edge_t;

  -- Everything needed to fill one triangle
  type setup_t is record
    x0, x1 : pixel_x_t;            -- bounding box, both ends included
    y0, y1 : pixel_y_t;
    edges  : edges_t;
  end record;
end package;

package body trixel_pkg is
  function pixel_address(x : pixel_x_t; y : pixel_y_t) return pixel_addr_t is
  begin
    -- y * 320 = y * 256 + y * 64: two shifts and an addition, no multiplier
    return resize(y & x"00", pixel_addr_t'length) + (y & "000000") + x;
  end function;
end package body;
