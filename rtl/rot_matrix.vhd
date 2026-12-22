-- Builds the matrix that turns the model: first around the vertical axis (yaw), then
-- it tilts it towards the viewer (pitch).
--
--            |     cos y        0         sin y      |
--   matrix = |  sin p * sin y   cos p   -sin p * cos y |
--            | -cos p * sin y   sin p    cos p * cos y |
--
-- This runs once per frame, so one multiplier does the four products in turn.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.trixel_pkg.all;

entity rot_matrix is
  port (
    clk    : in  std_logic;
    rst    : in  std_logic;
    start  : in  std_logic;
    pitch  : in  angle_t;
    yaw    : in  angle_t;
    matrix : out matrix_t;   -- stays until the next start
    done   : out std_logic   -- one clock
  );
end entity;

architecture rtl of rot_matrix is
  constant ZERO : signed(15 downto 0) := (others => '0');

  signal running : std_logic := '0';
  signal step    : natural range 0 to 6 := 0;

  signal yaw_kept, angle : angle_t;
  signal sine, cosine    : signed(15 downto 0);
  signal sin_p, cos_p, sin_y, cos_y : signed(15 downto 0);

  signal a, b    : signed(15 downto 0);
  signal product : signed(31 downto 0);  -- Q4.28
  signal rounded : signed(15 downto 0);  -- Q2.14
begin
  angle <= pitch when running = '0' else yaw_kept;
  table : entity work.sincos
    port map (clk => clk, angle => angle, sine => sine, cosine => cosine);

  a <= sin_p when step = 2 or step = 3 else cos_p;
  b <= sin_y when step = 2 or step = 4 else cos_y;

  -- Adding a half before dropping 14 bits rounds to the nearest.
  rounded <= resize(shift_right(product + 2 ** 13, 14), 16);

  process (clk)
  begin
    if rising_edge(clk) then
      done    <= '0';
      product <= a * b;

      if running = '1' then
        step <= step + 1 when step < 6 else 0;
        case step is
          when 0 =>  -- the table shows the pitch now
            sin_p <= sine;
            cos_p <= cosine;
          when 1 =>  -- and one clock later the yaw
            sin_y <= sine;
            cos_y <= cosine;
          when 2 =>
            matrix(0) <= (x => cos_y, y => ZERO, z => sin_y);
            matrix(1).y <= cos_p;
            matrix(2).y <= sin_p;
          -- 'product' holds what was multiplied one step earlier.
          when 3 =>
            matrix(1).x <= rounded;
          when 4 =>
            matrix(1).z <= -rounded;
          when 5 =>
            matrix(2).x <= -rounded;
          when 6 =>
            matrix(2).z <= rounded;
            running <= '0';
            done    <= '1';
        end case;
      elsif start = '1' then
        running  <= '1';
        step     <= 0;
        yaw_kept <= yaw;
      end if;

      if rst = '1' then
        running <= '0';
        done    <= '0';
      end if;
    end if;
  end process;
end architecture;
