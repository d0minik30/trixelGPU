-- Projects one point onto the screen. Things look smaller the farther away they are:
--
--   scale    = 300 / distance       one division
--   screen x = 160 + x * scale      two multiplications
--   screen y = 120 - y * scale      minus, because screen rows count downwards
--   depth    = scale / 4            larger is nearer
--
-- The camera is at z = 3, so the distance is 3 - z. Points nearer than 1.0 are
-- reported as too close. This also catches those behind the camera.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.trixel_pkg.all;

entity project is
  port (
    clk    : in  std_logic;
    rst    : in  std_logic;
    start  : in  std_logic;  -- only while no point is being projected
    point  : in  rotated_t;  -- each coordinate between -3.5 and 3.5
    result : out projected_t;  -- stays until the next start
    done   : out std_logic   -- one clock
  );
end entity;

architecture rtl of project is
  constant CAMERA   : signed(18 downto 0) := to_signed(3 * 2 ** 14, 19);  -- Q5.14
  constant NEAREST  : signed(18 downto 0) := to_signed(1 * 2 ** 14, 19);
  constant MIDDLE_X : signed(15 downto 0) := to_signed(SCREEN_W / 2 * 16, 16);  -- Q12.4
  constant MIDDLE_Y : signed(15 downto 0) := to_signed(SCREEN_H / 2 * 16, 16);

  -- 300 with 23 fraction bits. Divided by a distance with 14 of them, 9 are left.
  constant ZOOM : unsigned(31 downto 0) := shift_left(to_unsigned(300, 32), 23);

  type state_t is (IDLE, MEASURE, DIVIDE, MULTIPLY, FINISH);
  signal state : state_t := IDLE;

  signal x, y      : signed(17 downto 0);
  signal distance  : signed(18 downto 0);
  signal near      : std_logic;
  signal divide_start, divide_done : std_logic;
  signal quotient  : unsigned(31 downto 0);
  signal scale     : unsigned(17 downto 0);            -- UQ9.9
  signal product_x, product_y : signed(36 downto 0);   -- Q.23

  -- Q.23 to Q.4, rounded to the nearest
  function to_screen(product : signed(36 downto 0)) return signed is
  begin
    return resize(shift_right(product + 2 ** 18, 19), 16);
  end function;
begin
  near         <= '1' when distance < NEAREST else '0';
  divide_start <= '1' when state = MEASURE and near = '0' else '0';
  scale        <= quotient(17 downto 0);  -- at most 300.0, because distance >= 1.0

  division : entity work.divider
    generic map (NUMERATOR_BITS => 32, DENOMINATOR_BITS => 18)
    port map (clk => clk, rst => rst, start => divide_start, numerator => ZOOM,
              denominator => unsigned(distance(17 downto 0)), quotient => quotient,
              done => divide_done);

  process (clk)
  begin
    if rising_edge(clk) then
      done <= '0';

      case state is
        when IDLE =>
          if start = '1' then
            x        <= point.x;
            y        <= point.y;
            distance <= CAMERA - point.z;
            state    <= MEASURE;
          end if;

        when MEASURE =>
          result.too_close <= near;
          done  <= near;
          state <= IDLE when near = '1' else DIVIDE;

        when DIVIDE =>
          if divide_done = '1' then
            state <= MULTIPLY;
          end if;

        when MULTIPLY =>
          product_x <= x * signed('0' & scale);
          product_y <= y * signed('0' & scale);
          state     <= FINISH;

        when FINISH =>
          result.at.x  <= MIDDLE_X + to_screen(product_x);
          result.at.y  <= MIDDLE_Y - to_screen(product_y);
          result.depth <= scale(17 downto 2);
          done  <= '1';
          state <= IDLE;
      end case;

      if rst = '1' then
        state <= IDLE;
        done  <= '0';
      end if;
    end if;
  end process;
end architecture;
