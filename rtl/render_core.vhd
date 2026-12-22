-- The renderer: draws the model from the model memory into the hidden frame buffer.
--
--   model_mem -> vec_rotate -> project -> projected vertices     once per vertex
--                                                |
--   model_mem ------------------------------> tri_fetch -> tri_draw -> depth_test
--      |                                                       |
--      +-----> vec_rotate -> lighting -------------------------+  once per triangle
--
-- render_ctrl starts one unit after the other. rot_matrix runs once per frame, while
-- the buffers are being cleared. There is only one vec_rotate: it turns the vertices
-- first, and later the direction that each triangle faces.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.trixel_pkg.all;

entity render_core is
  generic (
    MODEL : string := ""  -- the model at power-up, see model_mem.vhd
  );
  port (
    clk         : in  std_logic;
    rst         : in  std_logic;
    frame_start : in  std_logic;
    -- These four are read when a new frame begins.
    pitch       : in  angle_t;
    yaw         : in  angle_t;
    wireframe   : in  std_logic;
    lit         : in  std_logic;  -- no effect on wireframe
    -- To load another model: loading = '1', write everything, loading = '0'
    loading     : in  std_logic;
    load        : in  model_write_t;
    -- To the frame buffer
    swap        : out std_logic;
    we          : out std_logic;
    waddr       : out pixel_addr_t;
    wdata       : out color_t
  );
end entity;

architecture rtl of render_core is
  signal begin_frame, clear_done : std_logic;
  signal wire_mode, lights_on : std_logic := '0';
  signal matrix    : matrix_t;

  signal vertex_count   : vertex_count_t;
  signal triangle_count : triangle_count_t;
  signal vertex_index   : vertex_index_t;
  signal triangle_index : triangle_index_t;
  signal vertex         : vector_t;
  signal triangle       : triangle_t;

  signal vertex_start, rotate_done, project_done : std_logic;
  signal rotate_start, project_start, light_start : std_logic;
  signal for_triangle : std_logic := '0';  -- vec_rotate has the normal of a triangle
  signal to_rotate : vector_t;
  signal rotated   : rotated_t;
  signal projected : projected_t;

  -- Memory of the projected vertices
  constant PROJECTED_BITS : positive := 49;
  signal fetch_index    : vertex_index_t;
  signal projected_word : std_logic_vector(PROJECTED_BITS - 1 downto 0);
  signal fetched_word   : std_logic_vector(PROJECTED_BITS - 1 downto 0);
  signal fetched        : projected_t;

  signal fetch_start, fetch_done, drawable, triangle_start, light_done, draw_done : std_logic;
  signal corners : corners_t;
  signal depths  : depths_t;

  signal pixel_valid, pixels_busy : std_logic;
  signal x     : pixel_x_t;
  signal y     : pixel_y_t;
  signal depth : depth_t;
  signal color : color_t;
begin
  control : entity work.render_ctrl
    port map (clk => clk, rst => rst, frame_start => frame_start, loading => loading,
              vertex_count => vertex_count, triangle_count => triangle_count, swap => swap,
              begin_frame => begin_frame, clear_done => clear_done, vertex_index => vertex_index,
              vertex_start => vertex_start, vertex_done => project_done,
              triangle_index => triangle_index, fetch_start => fetch_start,
              fetch_done => fetch_done, drawable => drawable, draw_start => triangle_start,
              draw_done => draw_done, pixels_busy => pixels_busy);

  process (clk)
  begin
    if rising_edge(clk) then
      if begin_frame = '1' then
        wire_mode <= wireframe;
        lights_on <= lit and not wireframe;  -- a line has no side to light
      end if;

      if vertex_start = '1' then
        for_triangle <= '0';
      elsif triangle_start = '1' then
        for_triangle <= '1';
      end if;
    end if;
  end process;

  memory : entity work.model_mem
    generic map (MODEL => MODEL)
    port map (clk => clk, load => load, vertex_index => vertex_index, vertex => vertex,
              triangle_index => triangle_index, triangle => triangle,
              vertex_count => vertex_count, triangle_count => triangle_count);

  -- Turning vertices and normals. The matrix needs 7 clocks and clearing 76,800, so it
  -- is always ready.
  make_matrix : entity work.rot_matrix
    port map (clk => clk, rst => rst, start => begin_frame, pitch => pitch, yaw => yaw,
              matrix => matrix, done => open);

  rotate_start <= vertex_start or triangle_start;
  to_rotate    <= widen(triangle.normal) when triangle_start = '1' else vertex;
  rotate : entity work.vec_rotate
    port map (clk => clk, rst => rst, start => rotate_start, matrix => matrix, vector => to_rotate,
              result => rotated, done => rotate_done);
  project_start <= rotate_done and not for_triangle;
  light_start   <= rotate_done and for_triangle;

  -- Vertices
  to_screen : entity work.project
    port map (clk => clk, rst => rst, start => project_start, point => rotated,
              result => projected, done => project_done);

  projected_word <= projected.too_close & std_logic_vector(projected.depth)
                    & std_logic_vector(projected.at.y) & std_logic_vector(projected.at.x);
  projected_vertices : entity work.ram_sdp
    generic map (DEPTH => MAX_VERTICES, WIDTH => PROJECTED_BITS)
    port map (clk => clk, we => project_done, waddr => vertex_index, wdata => projected_word,
              raddr => fetch_index, rdata => fetched_word);
  fetched <= (at => (x => signed(fetched_word(15 downto 0)), y => signed(fetched_word(31 downto 16))),
              depth => unsigned(fetched_word(47 downto 32)), too_close => fetched_word(48));

  -- Triangles
  fetch : entity work.tri_fetch
    port map (clk => clk, rst => rst, start => fetch_start, indices => triangle.corners,
              vertex_index => fetch_index, vertex => fetched, corners => corners,
              depths => depths, drawable => drawable, done => fetch_done);

  light : entity work.lighting
    port map (clk => clk, rst => rst, start => light_start, lit => lights_on, normal => rotated,
              color => triangle.color, shaded => color, done => light_done);

  draw : entity work.tri_draw
    port map (clk => clk, rst => rst, start => light_done, wireframe => wire_mode,
              corners => corners, depths => depths, valid => pixel_valid, x => x, y => y,
              depth => depth, done => draw_done);

  test : entity work.depth_test
    port map (clk => clk, rst => rst, clear => begin_frame, clear_done => clear_done,
              valid => pixel_valid, x => x, y => y, depth => depth, color => color,
              busy => pixels_busy, we => we, waddr => waddr, wdata => wdata);
end architecture;
