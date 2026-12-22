-- Draws one triangle, either filled or only its three sides (wireframe).
--
--   filled:     tri_setup -> tri_raster    only if it faces the viewer
--   wireframe:  line_draw, three times     whichever way it faces
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.trixel_pkg.all;

entity tri_draw is
  port (
    clk       : in  std_logic;
    rst       : in  std_logic;
    start     : in  std_logic;  -- only while no triangle is being drawn
    wireframe : in  std_logic;
    corners   : in  corners_t;  -- counter-clockwise on the screen
    valid     : out std_logic;
    x         : out pixel_x_t;
    y         : out pixel_y_t;
    done      : out std_logic   -- one clock, not before the last pixel
  );
end entity;

architecture rtl of tri_draw is
  type state_t is (IDLE, PREPARE, FILL, START_LINE, LINE);
  signal state  : state_t := IDLE;
  signal corner : corners_t;
  signal side   : natural range 0 to 2 := 0;

  signal setup_start, setup_done, visible : std_logic;
  signal setup : setup_t;

  signal fill_start, fill_valid, fill_done : std_logic;
  signal fill_x : pixel_x_t;
  signal fill_y : pixel_y_t;

  signal line_start, line_valid, line_done : std_logic;
  signal line_x : pixel_x_t;
  signal line_y : pixel_y_t;
  signal from_corner, to_corner : point_t;
begin
  setup_start <= start and not wireframe when state = IDLE else '0';
  fill_start  <= setup_done and visible;
  line_start  <= '1' when state = START_LINE else '0';

  prepare_unit : entity work.tri_setup
    port map (clk => clk, rst => rst, start => setup_start, corners => corners,
              done => setup_done, visible => visible, setup => setup, double_area => open);

  fill_unit : entity work.tri_raster
    port map (clk => clk, rst => rst, start => fill_start, setup => setup,
              valid => fill_valid, x => fill_x, y => fill_y, done => fill_done);

  -- Dropping the 4 fraction bits gives the pixel in which a corner lies.
  from_corner <= corner(side);
  to_corner   <= corner(side + 1) when side < 2 else corner(0);
  line_unit : entity work.line_draw
    port map (clk => clk, rst => rst, start => line_start,
              x0 => from_corner.x(15 downto 4), y0 => from_corner.y(15 downto 4),
              x1 => to_corner.x(15 downto 4), y1 => to_corner.y(15 downto 4),
              valid => line_valid, x => line_x, y => line_y, done => line_done);

  process (clk)
  begin
    if rising_edge(clk) then
      done  <= '0';
      valid <= fill_valid or line_valid;
      if line_valid = '1' then
        x <= line_x;
        y <= line_y;
      elsif fill_valid = '1' then
        x <= fill_x;
        y <= fill_y;
      end if;

      case state is
        when IDLE =>
          side <= 0;
          if start = '1' then
            corner <= corners;
            state  <= START_LINE when wireframe = '1' else PREPARE;
          end if;

        when PREPARE =>
          if setup_done = '1' then
            state <= FILL when visible = '1' else IDLE;
            done  <= not visible;
          end if;

        when FILL =>
          if fill_done = '1' then
            state <= IDLE;
            done  <= '1';
          end if;

        when START_LINE =>
          state <= LINE;

        when LINE =>
          if line_done = '1' then
            if side < 2 then
              side  <= side + 1;
              state <= START_LINE;
            else
              state <= IDLE;
              done  <= '1';
            end if;
          end if;
      end case;

      if rst = '1' then
        state <= IDLE;
        done  <= '0';
        valid <= '0';
      end if;
    end if;
  end process;
end architecture;
