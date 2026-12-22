-- Draws a line between two pixels, one pixel per clock (Bresenham's method).
--
-- In every step the line moves by one pixel in x, in y or in both. 'error' says on
-- which side of the true line the current pixel lies, and so which move is next.
-- This needs only additions and comparisons.
--
-- Pixels off the screen are stepped through but not output.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.trixel_pkg.all;

entity line_draw is
  port (
    clk    : in  std_logic;
    rst    : in  std_logic;
    start  : in  std_logic;              -- only while no line is being drawn
    x0, y0 : in  signed(11 downto 0);    -- in pixels, may lie off the screen
    x1, y1 : in  signed(11 downto 0);
    valid  : out std_logic;
    x      : out pixel_x_t;
    y      : out pixel_y_t;
    done   : out std_logic               -- one clock, together with the last pixel
  );
end entity;

architecture rtl of line_draw is
  type state_t is (IDLE, MEASURE, PREPARE, DRAW);
  signal state : state_t := IDLE;

  signal pos_x, pos_y : signed(11 downto 0) := (others => '0');
  signal end_x, end_y : signed(11 downto 0) := (others => '0');
  signal go_right     : std_logic := '0';
  signal dx, dy       : signed(12 downto 0) := (others => '0');  -- lengths, never negative
  signal error        : signed(13 downto 0) := (others => '0');

  signal move_x, move_y, at_end, on_screen : std_logic;
begin
  move_x <= '1' when (error & '0') >= -resize(dy, 15) else '0';
  move_y <= '1' when (error & '0') <= dx else '0';
  at_end <= '1' when pos_x = end_x and pos_y = end_y else '0';
  on_screen <= '1' when pos_x >= 0 and pos_x < SCREEN_W and pos_y >= 0 and pos_y < SCREEN_H
               else '0';

  process (clk)
    variable next_error : signed(13 downto 0);
  begin
    if rising_edge(clk) then
      valid <= '0';
      done  <= '0';

      case state is
        when IDLE =>
          if start = '1' then
            -- Always draw downwards. Then a line has the same pixels in both
            -- directions, which matters for sides that two triangles share.
            if y0 < y1 or (y0 = y1 and x0 <= x1) then
              pos_x <= x0;
              pos_y <= y0;
              end_x <= x1;
              end_y <= y1;
            else
              pos_x <= x1;
              pos_y <= y1;
              end_x <= x0;
              end_y <= y0;
            end if;
            state <= MEASURE;
          end if;

        when MEASURE =>
          dy <= resize(end_y, 13) - pos_y;
          if pos_x < end_x then
            go_right <= '1';
            dx <= resize(end_x, 13) - pos_x;
          else
            go_right <= '0';
            dx <= resize(pos_x, 13) - end_x;
          end if;
          state <= PREPARE;

        when PREPARE =>
          error <= resize(dx, 14) - dy;
          state <= DRAW;

        when DRAW =>
          valid <= on_screen;
          x     <= unsigned(pos_x(x'range));
          y     <= unsigned(pos_y(y'range));

          next_error := error;
          if move_x = '1' then
            next_error := next_error - dy;
            pos_x <= pos_x + 1 when go_right = '1' else pos_x - 1;
          end if;
          if move_y = '1' then
            next_error := next_error + dx;
            pos_y <= pos_y + 1;
          end if;
          error <= next_error;

          if at_end = '1' then
            done  <= '1';
            state <= IDLE;
          end if;
      end case;

      if rst = '1' then
        state <= IDLE;
        valid <= '0';
        done  <= '0';
      end if;
    end if;
  end process;
end architecture;
