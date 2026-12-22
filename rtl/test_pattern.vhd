-- Draws a test picture into the frame buffer, once per frame.
--
--   upper half:  8 colour bars, to find swapped colour wires
--   lower half:  brightness ramps for red, green, blue and grey, 16 steps each,
--                to find broken or swapped bits within a colour
--   border:      white, to see whether the monitor shows every edge
--   box:         inverts what is below it and moves to the right, which shows
--                that the buffers are swapped and that nothing tears
--
-- The outputs are the same as those of the 3D renderer that will replace this.
-- At frame_start the finished frame is shown (swap) and the next one is begun.
-- If the frame is not finished, the old one stays on screen.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.trixel_pkg.all;

entity test_pattern is
  generic (
    BOX_STEP : positive := 1  -- pixels per frame
  );
  port (
    clk         : in  std_logic;
    rst         : in  std_logic;
    frame_start : in  std_logic;
    swap        : out std_logic;
    we          : out std_logic;
    waddr       : out pixel_addr_t;
    wdata       : out color_t
  );
end entity;

architecture rtl of test_pattern is
  constant BOX_SIZE   : natural := 16;
  constant BOX_TOP    : natural := 52;
  constant BOX_MAX    : natural := SCREEN_W - BOX_SIZE;
  constant BAR_WIDTH  : natural := SCREEN_W / 8;
  constant STEP_WIDTH : natural := SCREEN_W / 16;

  type bars_t is array (0 to 7) of color_t;
  constant BARS : bars_t := (x"FFF", x"FF0", x"0FF", x"0F0", x"F0F", x"F00", x"00F", x"000");

  signal drawing  : std_logic := '0';
  signal finished : std_logic := '0';  -- the hidden buffer holds a complete frame
  signal box_x    : natural range 0 to BOX_MAX := 0;

  -- Position of the pixel being drawn. The bar and the brightness step are
  -- counted along with it, which avoids dividing x by 40 and by 20.
  signal addr     : pixel_addr_t := (others => '0');
  signal x        : natural range 0 to SCREEN_W - 1 := 0;
  signal y        : natural range 0 to SCREEN_H - 1 := 0;
  signal bar      : unsigned(2 downto 0) := (others => '0');
  signal bar_col  : natural range 0 to BAR_WIDTH - 1 := 0;
  signal step     : unsigned(3 downto 0) := (others => '0');
  signal step_col : natural range 0 to STEP_WIDTH - 1 := 0;

  signal level : std_logic_vector(3 downto 0);
  signal color : color_t;
begin
  level <= std_logic_vector(step);

  choose_color : process (all)
  begin
    if y < 120 then
      color <= BARS(to_integer(bar));
    elsif y < 150 then
      color <= level & x"00";
    elsif y < 180 then
      color <= x"0" & level & x"0";
    elsif y < 210 then
      color <= x"00" & level;
    else
      color <= level & level & level;
    end if;

    if x >= box_x and x < box_x + BOX_SIZE and y >= BOX_TOP and y < BOX_TOP + BOX_SIZE then
      color <= not BARS(to_integer(bar));
    end if;

    if x = 0 or x = SCREEN_W - 1 or y = 0 or y = SCREEN_H - 1 then
      color <= x"FFF";
    end if;
  end process;

  process (clk)
  begin
    if rising_edge(clk) then
      swap <= '0';
      we   <= drawing;

      if drawing = '1' then
        waddr <= addr;
        wdata <= color;
        addr <= addr + 1;
        if step_col = STEP_WIDTH - 1 then
          step_col <= 0;
          step     <= step + 1;  -- wraps to 0 at the end of the line
        else
          step_col <= step_col + 1;
        end if;
        if bar_col = BAR_WIDTH - 1 then
          bar_col <= 0;
          bar     <= bar + 1;    -- wraps to 0 at the end of the line
        else
          bar_col <= bar_col + 1;
        end if;

        if x < SCREEN_W - 1 then
          x <= x + 1;
        else
          x <= 0;
          if y < SCREEN_H - 1 then
            y <= y + 1;
          else
            y        <= 0;
            addr     <= (others => '0');
            drawing  <= '0';
            finished <= '1';
            box_x    <= box_x + BOX_STEP when box_x + BOX_STEP <= BOX_MAX else 0;
          end if;
        end if;
      elsif frame_start = '1' then
        swap     <= finished;
        finished <= '0';
        drawing  <= '1';
      end if;

      if rst = '1' then
        swap     <= '0';
        we       <= '0';
        drawing  <= '0';
        finished <= '0';
        box_x    <= 0;
        addr     <= (others => '0');
        x        <= 0;
        y        <= 0;
        bar      <= (others => '0');
        bar_col  <= 0;
        step     <= (others => '0');
        step_col <= 0;
      end if;
    end if;
  end process;
end architecture;
