-- Prepares the depth of one triangle, so that every pixel needs only one addition.
--
-- The depth is a flat plane over the triangle. This calculates how much it grows from
-- one pixel to the next and its value at the first pixel of the bounding box:
--
--   step_x = (d2 * dy1 - d1 * dy2) / double_area      d1, dx1, dy1: from corner 0 to 1
--   step_y = (d1 * dx2 - d2 * dx1) / double_area      d2, dx2, dy2: from corner 0 to 2
--   value  = depth of corner 0 + step_x * right + step_y * down
--
-- Seen almost edge-on, the steps get far too big for 28 bits. That does no harm.
-- All sums wrap around like the odometer of a car, and going 1,000,010 forward on
-- a six-digit odometer ends at the same number as going 10 forward. So the result is
-- right wherever the true depth fits, which is everywhere inside the triangle.
--
-- One divider and two multipliers do everything in turn. It takes about 115 clocks.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.trixel_pkg.all;

entity depth_setup is
  port (
    clk         : in  std_logic;
    rst         : in  std_logic;
    start       : in  std_logic;  -- only while no triangle is being prepared
    -- All of these must stay the same until done.
    corners     : in  corners_t;
    depths      : in  depths_t;   -- not close to 0 or 65,535, 'project' never gives those
    x0          : in  pixel_x_t;  -- first pixel of the bounding box
    y0          : in  pixel_y_t;
    double_area : in  signed(35 downto 0);  -- more than zero
    plane       : out depth_plane_t;  -- stays until the next start
    done        : out std_logic   -- one clock
  );
end entity;

architecture rtl of depth_setup is
  type state_t is (IDLE, SUBTRACT, LOAD_X, LOAD_Y, KEEP_X, KEEP_Y, START_X, DIVIDE_X,
                   START_Y, DIVIDE_Y, LOAD_VALUE, MULTIPLY_VALUE, ADD_VALUE);
  signal state : state_t := IDLE;

  signal d1, d2, dx1, dx2, dy1, dy2, right, down : signed(16 downto 0);

  -- Two multipliers with a register before and after them. Of the products for the
  -- first pixel, only the lowest 32 bits are needed.
  signal a1, a2 : signed(31 downto 0);
  signal b1, b2 : signed(16 downto 0);
  signal product1, product2 : signed(48 downto 0);
  signal difference : signed(34 downto 0);
  signal sum        : unsigned(31 downto 0);

  signal numerator_x, numerator_y, numerator : signed(34 downto 0);
  signal size       : unsigned(34 downto 0);
  signal quotient   : unsigned(50 downto 0);
  signal step       : unsigned(31 downto 0);
  signal divide_start, divide_done : std_logic;
  signal step_x, step_y : unsigned(31 downto 0);
begin
  difference <= resize(product1, 35) - resize(product2, 35);
  sum        <= unsigned(product1(31 downto 0)) + unsigned(product2(31 downto 0));

  -- The divider only knows positive numbers, so the sign is put back afterwards.
  numerator    <= numerator_x when state = START_X or state = DIVIDE_X else numerator_y;
  size         <= unsigned(abs numerator);
  divide_start <= '1' when state = START_X or state = START_Y else '0';
  step         <= quotient(31 downto 0) when numerator >= 0 else 0 - quotient(31 downto 0);

  division : entity work.divider
    generic map (NUMERATOR_BITS => 51, DENOMINATOR_BITS => 36)
    port map (clk => clk, rst => rst, start => divide_start, numerator => size & x"0000",
              denominator => unsigned(double_area), quotient => quotient, done => divide_done);

  process (clk)
  begin
    if rising_edge(clk) then
      done <= '0';
      -- One clock after each LOAD state
      if state = LOAD_Y or state = KEEP_X or state = MULTIPLY_VALUE then
        product1 <= a1 * b1;
        product2 <= a2 * b2;
      end if;

      case state is
        when IDLE =>
          if start = '1' then
            state <= SUBTRACT;
          end if;

        when SUBTRACT =>
          d1    <= signed('0' & depths(1)) - signed('0' & depths(0));
          d2    <= signed('0' & depths(2)) - signed('0' & depths(0));
          dx1   <= resize(corners(1).x, 17) - corners(0).x;
          dx2   <= resize(corners(2).x, 17) - corners(0).x;
          dy1   <= resize(corners(1).y, 17) - corners(0).y;
          dy2   <= resize(corners(2).y, 17) - corners(0).y;
          right <= signed(resize(x0 & "1000", 17)) - corners(0).x;  -- centre of the pixel
          down  <= signed(resize(y0 & "1000", 17)) - corners(0).y;
          state <= LOAD_X;

        when LOAD_X =>
          a1    <= resize(d2, 32);
          b1    <= dy1;
          a2    <= resize(d1, 32);
          b2    <= dy2;
          state <= LOAD_Y;

        when LOAD_Y =>
          a1    <= resize(d1, 32);
          b1    <= dx2;
          a2    <= resize(d2, 32);
          b2    <= dx1;
          state <= KEEP_X;

        when KEEP_X =>
          numerator_x <= difference;
          state       <= KEEP_Y;

        when KEEP_Y =>
          numerator_y <= difference;
          state       <= START_X;

        when START_X =>
          state <= DIVIDE_X;

        when DIVIDE_X =>
          if divide_done = '1' then
            step_x <= step;
            state  <= START_Y;
          end if;

        when START_Y =>
          state <= DIVIDE_Y;

        when DIVIDE_Y =>
          if divide_done = '1' then
            step_y <= step;
            state  <= LOAD_VALUE;
          end if;

        when LOAD_VALUE =>
          a1    <= signed(step_x);
          b1    <= right;
          a2    <= signed(step_y);
          b2    <= down;
          state <= MULTIPLY_VALUE;

        when MULTIPLY_VALUE =>
          state <= ADD_VALUE;

        when ADD_VALUE =>
          -- 'right' and 'down' count 1/16 pixels, so 4 more bits are dropped here.
          plane.value <= (depths(0) & x"000") + sum(31 downto 4);
          done  <= '1';
          state <= IDLE;
      end case;

      if rst = '1' then
        state <= IDLE;
        done  <= '0';
      end if;
    end if;
  end process;

  plane.step_x <= step_x(depth_sum_t'range);
  plane.step_y <= step_y(depth_sum_t'range);
end architecture;
