-- Prepares one triangle for filling. This is done once per triangle, so that
-- afterwards every pixel needs only additions.
--
-- 1. The bounding box: the smallest rectangle of pixels around the triangle, cut
--    off at the screen border.
-- 2. For each of the three sides a formula that says on which side of it a point
--    lies:   value = dy * (px - ax) - dx * (py - ay)
--    It grows by a constant (16 * dy) for every pixel to the right and by another
--    (-16 * dx) for every pixel down. A pixel is inside the triangle if all three
--    values are zero or more.
--
-- The corners must be counter-clockwise on the screen. Triangles that face away,
-- have no area or lie off the screen are reported as not visible.
--
-- The three sides use the same two multipliers one after the other.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.trixel_pkg.all;

entity tri_setup is
  port (
    clk     : in  std_logic;
    rst     : in  std_logic;
    start   : in  std_logic;  -- only while no triangle is being prepared
    corners : in  corners_t;
    done    : out std_logic;  -- one clock; the outputs then stay until the next start
    visible : out std_logic;
    setup   : out setup_t;
    double_area : out signed(35 downto 0)  -- twice the area of the triangle
  );
end entity;

architecture rtl of tri_setup is
  function min3(a, b, c : screen_t) return screen_t is
    variable result : screen_t := a;
  begin
    if b < result then
      result := b;
    end if;
    if c < result then
      result := c;
    end if;
    return result;
  end function;

  function max3(a, b, c : screen_t) return screen_t is
    variable result : screen_t := a;
  begin
    if b > result then
      result := b;
    end if;
    if c > result then
      result := c;
    end if;
    return result;
  end function;

  -- First pixel whose centre is at or after this position, but at least 0
  function first_pixel(position : screen_t) return signed is
    constant PIXEL : signed(12 downto 0) := resize(shift_right(resize(position, 17) + 7, 4), 13);
  begin
    if PIXEL < 0 then
      return to_signed(0, 13);
    end if;
    return PIXEL;
  end function;

  -- Last pixel whose centre is at or before this position, but at most 'limit'
  function last_pixel(position : screen_t; limit : natural) return signed is
    constant PIXEL : signed(12 downto 0) := resize(shift_right(resize(position, 17) - 8, 4), 13);
  begin
    if PIXEL > limit then
      return to_signed(limit, 13);
    end if;
    return PIXEL;
  end function;

  type state_t is (IDLE, FIND_BOX, CUT_BOX, CHECK_BOX, SIDES);
  signal state : state_t := IDLE;
  signal count : natural range 0 to 6 := 0;

  signal corner : corners_t;
  signal min_x, max_x, min_y, max_y : screen_t;
  signal x0, x1, y0, y1 : signed(12 downto 0);

  -- Each side passes through four registers: differences, products, value, result.
  signal dx, dy, rx, ry   : signed(16 downto 0);
  signal dx_2, dy_2       : signed(16 downto 0);
  signal dx_3, dy_3       : signed(16 downto 0);
  signal product_1, product_2 : signed(33 downto 0);
  signal value            : signed(35 downto 0);
begin
  process (clk)
    variable a, b : point_t;
    variable side : natural range 0 to 2;
  begin
    if rising_edge(clk) then
      done <= '0';

      case state is
        when IDLE =>
          if start = '1' then
            corner <= corners;
            state  <= FIND_BOX;
          end if;

        when FIND_BOX =>
          min_x <= min3(corner(0).x, corner(1).x, corner(2).x);
          max_x <= max3(corner(0).x, corner(1).x, corner(2).x);
          min_y <= min3(corner(0).y, corner(1).y, corner(2).y);
          max_y <= max3(corner(0).y, corner(1).y, corner(2).y);
          state <= CUT_BOX;

        when CUT_BOX =>
          x0 <= first_pixel(min_x);
          x1 <= last_pixel(max_x, SCREEN_W - 1);
          y0 <= first_pixel(min_y);
          y1 <= last_pixel(max_y, SCREEN_H - 1);
          state <= CHECK_BOX;

        when CHECK_BOX =>
          count       <= 0;
          double_area <= (others => '0');
          if x0 > x1 or y0 > y1 then  -- no pixel at all
            visible <= '0';
            done    <= '1';
            state   <= IDLE;
          else
            state <= SIDES;
          end if;

        when SIDES =>
          count <= count + 1 when count < 6 else 0;

          -- Register 1, sides 0..2 in counts 0..2. The pixel centre is at 16x + 8.
          side := count when count <= 2 else 0;
          a := corner(side);
          b := corner(side + 1) when side < 2 else corner(0);
          dx <= resize(b.x, 17) - a.x;
          dy <= resize(b.y, 17) - a.y;
          rx <= signed(x0 & "1000") - a.x;
          ry <= signed(y0 & "1000") - a.y;

          -- Register 2
          product_1 <= dy * rx;
          product_2 <= dx * ry;
          dx_2 <= dx;
          dy_2 <= dy;

          -- Register 3
          value <= resize(product_1, 36) - product_2;
          dx_3  <= dx_2;
          dy_3  <= dy_2;

          -- Register 4, sides 0..2 in counts 3..5
          if count >= 3 and count <= 5 then
            side := count - 3;
            -- A pixel centre exactly on a side counts as inside only for left and
            -- top sides. So of two neighbours only one draws it, never both.
            if dy_3 > 0 or (dy_3 = 0 and dx_3 < 0) then
              setup.edges(side).value <= value;
            else
              setup.edges(side).value <= value - 1;
            end if;
            setup.edges(side).step_x <= dy_3 & "0000";
            setup.edges(side).step_y <= -(dx_3 & "0000");
            -- The three values add up to twice the area, for any pixel.
            double_area <= double_area + value;
          end if;

          if count = 6 then
            visible <= '1' when double_area > 0 else '0';
            done    <= '1';
            state   <= IDLE;
          end if;
      end case;

      if rst = '1' then
        state   <= IDLE;
        done    <= '0';
        visible <= '0';
      end if;
    end if;
  end process;

  setup.x0 <= unsigned(x0(pixel_x_t'range));
  setup.x1 <= unsigned(x1(pixel_x_t'range));
  setup.y0 <= unsigned(y0(pixel_y_t'range));
  setup.y1 <= unsigned(y1(pixel_y_t'range));
end architecture;
