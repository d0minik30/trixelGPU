-- Gives a triangle its brightness. Every triangle has one direction it faces, the
-- normal. The more directly it faces the light, the brighter it is:
--
--   brightness = AMBIENT + normal * LIGHT    (AMBIENT alone when it faces away)
--   colour     = colour * brightness         (red, green and blue on their own)
--
-- 'normal * LIGHT' is a dot product: x*x + y*y + z*z. It is largest when both point the
-- same way, and zero when the light only grazes the triangle.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.trixel_pkg.all;

entity lighting is
  port (
    clk    : in  std_logic;
    rst    : in  std_logic;
    start  : in  std_logic;  -- only while no triangle is being lit
    lit    : in  std_logic;  -- '0': keep the full colour
    normal : in  rotated_t;  -- these three must stay the same until done
    color  : in  color_t;
    shaded : out color_t;    -- stays until the next start
    done   : out std_logic   -- one clock
  );
end entity;

architecture rtl of lighting is
  -- Brightness is UQ1.8, so 256 means 1.0.
  constant FULL    : natural := 256;
  constant AMBIENT : natural := 96;  -- light from everywhere, so that no side is black
  -- Direction towards the light: from the upper left, in front of the model. Its length
  -- is 160, the brightness it adds to a triangle that faces it directly.
  constant LIGHT_X : signed(7 downto 0) := to_signed(-60, 8);
  constant LIGHT_Y : signed(7 downto 0) := to_signed(90, 8);
  constant LIGHT_Z : signed(7 downto 0) := to_signed(118, 8);

  signal step : std_logic_vector(1 to 3) := "000";  -- which of the steps below is next

  signal product_x, product_y, product_z : signed(25 downto 0);  -- Q12.14
  signal sum    : signed(27 downto 0);                           -- Q14.14
  signal direct : signed(13 downto 0);
  signal level  : unsigned(8 downto 0);
  signal red, green, blue : unsigned(12 downto 0);               -- UQ5.8
begin
  direct <= sum(27 downto 14);
  shaded <= std_logic_vector(red(11 downto 8)) & std_logic_vector(green(11 downto 8))
            & std_logic_vector(blue(11 downto 8));

  process (clk)
  begin
    if rising_edge(clk) then
      step <= start & step(1 to 2);
      done <= step(3);

      if start = '1' then
        product_x <= normal.x * LIGHT_X;
        product_y <= normal.y * LIGHT_Y;
        product_z <= normal.z * LIGHT_Z;
      end if;

      if step(1) = '1' then
        -- The extra half rounds to the nearest.
        sum <= resize(product_x, 28) + product_y + product_z + 2 ** 13;
      end if;

      if step(2) = '1' then
        if lit = '0' or direct > FULL - AMBIENT then
          level <= to_unsigned(FULL, 9);  -- only a normal that is too long gets above it
        elsif direct < 0 then
          level <= to_unsigned(AMBIENT, 9);
        else
          level <= AMBIENT + unsigned(direct(8 downto 0));
        end if;
      end if;

      if step(3) = '1' then
        red   <= unsigned(color(11 downto 8)) * level + 128;
        green <= unsigned(color(7 downto 4)) * level + 128;
        blue  <= unsigned(color(3 downto 0)) * level + 128;
      end if;

      if rst = '1' then
        step <= "000";
        done <= '0';
      end if;
    end if;
  end process;
end architecture;
