-- Demo for stage 3: a colour wheel of 12 triangles, filled or as wireframe.
--
-- All triangles share the centre, and each shares two sides with its neighbours, so
-- any gap or overlap would be visible. It has the outputs of the 3D renderer, which
-- replaces it in stage 4. Only this demo has its shape built in.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.trixel_pkg.all;

entity wheel_demo is
  port (
    clk         : in  std_logic;
    rst         : in  std_logic;
    frame_start : in  std_logic;
    wireframe   : in  std_logic;  -- read at frame_start
    swap        : out std_logic;
    we          : out std_logic;
    waddr       : out pixel_addr_t;
    wdata       : out color_t
  );
end entity;

architecture rtl of wheel_demo is
  constant TRIANGLES  : positive := 12;
  constant BACKGROUND : color_t := x"112";
  -- In 1/16 pixels, on purpose not on a whole pixel
  constant CENTER_X   : integer := 2565;
  constant CENTER_Y   : integer := 1923;

  -- Points on a circle with a radius of 105 pixels, every 30 degrees
  type offsets_t is array (0 to TRIANGLES - 1) of integer range -1680 to 1680;
  constant RIM_X : offsets_t :=
    (1680, 1455, 840, 0, -840, -1455, -1680, -1455, -840, 0, 840, 1455);
  constant RIM_Y : offsets_t :=
    (0, 840, 1455, 1680, 1455, 840, 0, -840, -1455, -1680, -1455, -840);

  type colors_t is array (0 to TRIANGLES - 1) of color_t;
  constant COLORS : colors_t := (x"F00", x"F80", x"FF0", x"8F0", x"0F0", x"0F8",
                                 x"0FF", x"08F", x"00F", x"80F", x"F0F", x"F08");

  function rim_point(i : natural) return point_t is
  begin
    return (x => to_signed(CENTER_X + RIM_X(i), screen_t'length),
            y => to_signed(CENTER_Y - RIM_Y(i), screen_t'length));  -- y grows downwards
  end function;

  type state_t is (IDLE, CLEAR, START_TRIANGLE, DRAW);
  signal state      : state_t := IDLE;
  signal finished   : std_logic := '0';  -- the hidden buffer holds a complete frame
  signal wire_mode  : std_logic := '0';
  signal clear_addr : pixel_addr_t := (others => '0');
  signal index      : natural range 0 to TRIANGLES - 1 := 0;

  signal corners : corners_t;
  signal start, valid, done : std_logic;
  signal x : pixel_x_t;
  signal y : pixel_y_t;
  signal pixel_addr : pixel_addr_t;
begin
  pixel_addr <= pixel_address(x, y);

  corners(0) <= (x => to_signed(CENTER_X, screen_t'length), y => to_signed(CENTER_Y, screen_t'length));
  corners(1) <= rim_point(index);
  corners(2) <= rim_point(index + 1) when index < TRIANGLES - 1 else rim_point(0);
  start      <= '1' when state = START_TRIANGLE else '0';

  drawing : entity work.tri_draw
    port map (clk => clk, rst => rst, start => start, wireframe => wire_mode,
              corners => corners, depths => (others => x"8000"), valid => valid, x => x, y => y,
              depth => open, done => done);

  process (clk)
  begin
    if rising_edge(clk) then
      swap <= '0';
      we   <= valid;
      if valid = '1' then
        waddr <= pixel_addr;
        wdata <= COLORS(index);
      end if;

      case state is
        when IDLE =>
          if frame_start = '1' then
            swap       <= finished;
            finished   <= '0';
            wire_mode  <= wireframe;
            clear_addr <= (others => '0');
            state      <= CLEAR;
          end if;

        when CLEAR =>
          we         <= '1';
          waddr      <= clear_addr;
          wdata      <= BACKGROUND;
          clear_addr <= clear_addr + 1;
          if clear_addr = SCREEN_PIXELS - 1 then
            index <= 0;
            state <= START_TRIANGLE;
          end if;

        when START_TRIANGLE =>
          state <= DRAW;

        when DRAW =>
          if done = '1' then
            if index < TRIANGLES - 1 then
              index <= index + 1;
              state <= START_TRIANGLE;
            else
              finished <= '1';
              state    <= IDLE;
            end if;
          end if;
      end case;

      if rst = '1' then
        state    <= IDLE;
        finished <= '0';
        swap     <= '0';
        we       <= '0';
      end if;
    end if;
  end process;
end architecture;
