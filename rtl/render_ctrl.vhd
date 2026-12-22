-- Decides what the renderer does next. For every frame:
--
--   1. show the finished frame, then clear the hidden one
--   2. rotate and project every vertex of the model
--   3. fetch and draw every triangle
--   4. wait until the last pixel is written
--
-- A frame that takes longer than one screen refresh just stays invisible until the
-- refresh after it is finished. While a new model is being loaded, no frame starts,
-- and one that was already being drawn is never shown.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.trixel_pkg.all;

entity render_ctrl is
  port (
    clk            : in  std_logic;
    rst            : in  std_logic;
    frame_start    : in  std_logic;  -- the screen is between two pictures
    loading        : in  std_logic;
    vertex_count   : in  vertex_count_t;
    triangle_count : in  triangle_count_t;
    swap           : out std_logic;  -- show the frame that was drawn
    begin_frame    : out std_logic;  -- take over the angles, start clearing
    clear_done     : in  std_logic;
    vertex_index   : out vertex_index_t;
    vertex_start   : out std_logic;
    vertex_done    : in  std_logic;
    triangle_index : out triangle_index_t;
    fetch_start    : out std_logic;
    fetch_done     : in  std_logic;
    drawable       : in  std_logic;  -- valid with fetch_done
    draw_start     : out std_logic;
    draw_done      : in  std_logic;
    pixels_busy    : in  std_logic   -- pixels are still on their way to the buffers
  );
end entity;

architecture rtl of render_ctrl is
  -- Each READ state gives the model memory the one clock it needs.
  type state_t is (IDLE, CLEAR, READ_VERTEX, START_VERTEX, WAIT_VERTEX,
                   READ_TRIANGLE, START_FETCH, WAIT_FETCH, WAIT_DRAW, LAST_PIXELS);
  signal state : state_t := IDLE;

  signal finished : std_logic := '0';  -- the hidden buffer holds a complete frame
  signal spoiled  : std_logic := '0';  -- the model changed while it was being drawn

  signal vertices_left  : vertex_count_t := (others => '0');
  signal triangles_left : triangle_count_t := (others => '0');
begin
  begin_frame  <= '1' when state = IDLE and frame_start = '1' and loading = '0' else '0';
  swap         <= '1' when state = IDLE and frame_start = '1' and finished = '1' else '0';
  vertex_start <= '1' when state = START_VERTEX else '0';
  fetch_start  <= '1' when state = START_FETCH else '0';
  draw_start   <= '1' when state = WAIT_FETCH and fetch_done = '1' and drawable = '1' else '0';

  process (clk)
  begin
    if rising_edge(clk) then
      if loading = '1' then
        spoiled <= '1';
      end if;

      case state is
        when IDLE =>
          if swap = '1' then
            finished <= '0';
          end if;
          if begin_frame = '1' then
            spoiled        <= '0';
            vertices_left  <= vertex_count;
            triangles_left <= triangle_count;
            vertex_index   <= (others => '0');
            triangle_index <= (others => '0');
            state          <= CLEAR;
          end if;

        when CLEAR =>
          if clear_done = '1' then
            state <= READ_VERTEX;
          end if;

        when READ_VERTEX =>
          state <= START_VERTEX when vertices_left > 0 else READ_TRIANGLE;

        when START_VERTEX =>
          state <= WAIT_VERTEX;

        when WAIT_VERTEX =>
          if vertex_done = '1' then
            vertex_index  <= vertex_index + 1;
            vertices_left <= vertices_left - 1;
            state         <= READ_VERTEX;
          end if;

        when READ_TRIANGLE =>
          state <= START_FETCH when triangles_left > 0 else LAST_PIXELS;

        when START_FETCH =>
          state <= WAIT_FETCH;

        when WAIT_FETCH | WAIT_DRAW =>
          if draw_start = '1' then
            state <= WAIT_DRAW;
          elsif fetch_done = '1' or draw_done = '1' then
            triangle_index <= triangle_index + 1;
            triangles_left <= triangles_left - 1;
            state          <= READ_TRIANGLE;
          end if;

        when LAST_PIXELS =>
          if pixels_busy = '0' then
            finished <= not spoiled and not loading;
            state    <= IDLE;
          end if;
      end case;

      if rst = '1' then
        state    <= IDLE;
        finished <= '0';
      end if;
    end if;
  end process;
end architecture;
