-- Draws one frame for every line of frames.txt (pitch, yaw, wireframe, lit) and saves
-- them as frame_0.ppm and so on. tb_render_core.py compares them with Python, and
-- tools/gif.py uses this testbench to make the GIF.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
use work.trixel_pkg.all;
use work.tb_pkg.all;
use work.image_pkg.all;

entity tb_render_core is
  generic (
    LOAD_OTHER : natural := 0  -- 1: first replace the model with the one in other_*.mem
  );
end entity;

architecture sim of tb_render_core is
  signal clk : std_logic := '0';
  signal rst : std_logic := '1';
  signal frame_start, wireframe, lit, loading : std_logic := '0';
  signal pitch, yaw : angle_t := (others => '0');
  signal load  : model_write_t := (NO_WRITE, (others => '0'), (others => '0'));
  signal swap, we : std_logic;
  signal waddr : pixel_addr_t;
  signal wdata : color_t;
begin
  clk <= not clk after CLK_PERIOD / 2;

  dut : entity work.render_core
    generic map (MODEL => "model")
    port map (clk => clk, rst => rst, frame_start => frame_start, pitch => pitch, yaw => yaw,
              wireframe => wireframe, lit => lit, loading => loading, load => load,
              swap => swap, we => we, waddr => waddr, wdata => wdata);

  stimulus : process
    -- Offers a new screen refresh this often. Far too often for a whole frame, so the
    -- renderer has to ignore most of them.
    constant REFRESH : positive := 1000;
    file frames : text open read_mode is "frames.txt";
    variable frame   : image_t(0 to SCREEN_PIXELS - 1) := (others => x"F0F");
    variable drawing : boolean := false;  -- a frame is on its way
    variable another : boolean := true;
    variable number, clocks : natural := 0;

    procedure tick is
    begin
      wait until rising_edge(clk);
      wait for 1 ns;
      if we = '1' then
        frame(to_integer(waddr)) := wdata;
      end if;
    end procedure;

    procedure load_file(name : string; kind : model_write_kind_t; width : positive; count : out natural) is
      file source : text open read_mode is name;
      variable row  : line;
      variable word : std_logic_vector(width - 1 downto 0);
      variable i    : natural := 0;
    begin
      while not endfile(source) loop
        readline(source, row);
        read(row, word);
        load <= (kind, to_unsigned(i, triangle_index_t'length), std_logic_vector(resize(unsigned(word), 72)));
        tick;
        i := i + 1;
      end loop;
      load.kind <= NO_WRITE;
      count := i;
    end procedure;

    procedure load_other_model is
      variable vertices, triangles : natural;
    begin
      loading <= '1';
      load_file("other_vertices.mem", WRITE_VERTEX, 48, vertices);
      load_file("other_triangles.mem", WRITE_TRIANGLE, 72, triangles);
      load <= (WRITE_COUNTS, (others => '0'),
               std_logic_vector(shift_left(to_unsigned(triangles, 72), 16) + vertices));
      tick;
      load.kind <= NO_WRITE;
      loading <= '0';
    end procedure;

    procedure next_view is
      variable row : line;
      variable a, b, c, d : integer;
    begin
      another := not endfile(frames);
      if another then
        readline(frames, row);
        read(row, a);
        read(row, b);
        read(row, c);
        read(row, d);
        pitch     <= to_unsigned(a, 16);
        yaw       <= to_unsigned(b, 16);
        wireframe <= '1' when c = 1 else '0';
        lit       <= '1' when d = 1 else '0';
      end if;
    end procedure;
  begin
    tick;
    rst <= '0';
    if LOAD_OTHER = 1 then
      load_other_model;
    end if;

    next_view;
    while another or drawing loop
      frame_start <= '1';
      wait for 1 ns;
      if swap = '1' then
        save_ppm("frame_" & integer'image(number) & ".ppm", frame, SCREEN_W);
        number  := number + 1;
        drawing := false;
      end if;
      tick;
      frame_start <= '0';
      if not drawing then  -- so a new frame has just begun, with the angles from before
        drawing := another;
        clocks  := 0;
        next_view;
      end if;
      for i in 1 to REFRESH loop
        tick;
      end loop;
      clocks := clocks + REFRESH;
      check(clocks < 1_680_000, "a frame takes longer than one screen refresh");
    end loop;
    finish_test;
  end process;
end architecture;
