-- Top level for the Digilent Nexys A7-100T. The port names are Digilent's.
--
-- Stage 4: a spinning 3D model, or the test pattern, is drawn into the hidden frame
-- buffer while the visible one is sent to the monitor.
--
--   switch 0   wireframe
--   switch 1   test pattern
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.trixel_pkg.all;

entity trixel_top is
  generic (
    MODEL : string := ""  -- the 3D model at power-up, see model_mem.vhd
  );
  port (
    CLK100MHZ  : in  std_logic;
    CPU_RESETN : in  std_logic;  -- red button, low while pressed
    SW         : in  std_logic_vector(1 downto 0);
    VGA_R      : out std_logic_vector(3 downto 0);
    VGA_G      : out std_logic_vector(3 downto 0);
    VGA_B      : out std_logic_vector(3 downto 0);
    VGA_HS     : out std_logic;
    VGA_VS     : out std_logic
  );
end entity;

architecture rtl of trixel_top is
  -- The button is not in step with the clock, so it passes two registers before
  -- it is used. They start at '1', which also resets the design after power-up.
  signal rst_sync : std_logic_vector(1 downto 0) := "11";
  signal rst      : std_logic;
  attribute ASYNC_REG : string;
  attribute ASYNC_REG of rst_sync : signal is "TRUE";

  signal pixel_tick, active, hsync, vsync, frame_start : std_logic;
  signal x, y : unsigned(9 downto 0);

  -- The switches are not in step with the clock either.
  signal sw_first, sw_sync : std_logic_vector(1 downto 0) := "00";
  attribute ASYNC_REG of sw_first, sw_sync : signal is "TRUE";

  -- Everything that can draw a frame has the same four outputs.
  type drawing_t is record
    swap, we : std_logic;
    addr     : pixel_addr_t;
    color    : color_t;
  end record;
  signal scene, pattern, shown : drawing_t;
  signal show_pattern : std_logic := '0';

  -- One turn takes 256 pictures sideways (4.3 s) and 512 up and down (8.6 s).
  constant PITCH_STEP : positive := 65536 / 512;
  constant YAW_STEP   : positive := 65536 / 256;
  constant FIRST_PITCH : angle_t := x"1000";
  constant FIRST_YAW   : angle_t := x"1800";
  signal pitch : angle_t := FIRST_PITCH;
  signal yaw   : angle_t := FIRST_YAW;

  signal raddr : pixel_addr_t;
  signal rdata : color_t;
begin
  process (CLK100MHZ)
  begin
    if rising_edge(CLK100MHZ) then
      rst_sync <= rst_sync(0) & not CPU_RESETN;
      sw_first <= SW;
      sw_sync  <= sw_first;

      -- Change only between two frames, so that no frame is a mixture.
      if frame_start = '1' then
        show_pattern <= sw_sync(1);
        pitch        <= pitch + PITCH_STEP;
        yaw          <= yaw + YAW_STEP;
      end if;
      if rst = '1' then
        pitch <= FIRST_PITCH;
        yaw   <= FIRST_YAW;
      end if;
    end if;
  end process;
  rst <= rst_sync(1);

  timing : entity work.vga_timing
    port map (clk => CLK100MHZ, rst => rst, pixel_tick => pixel_tick, x => x, y => y,
              active => active, hsync => hsync, vsync => vsync, frame_start => frame_start);

  -- Nothing loads another model yet, so the write port rests.
  draw_scene : entity work.render_core
    generic map (MODEL => MODEL)
    port map (clk => CLK100MHZ, rst => rst, frame_start => frame_start, pitch => pitch, yaw => yaw,
              wireframe => sw_sync(0), lit => '1', loading => '0',
              load => (NO_WRITE, (others => '0'), (others => '0')),
              swap => scene.swap, we => scene.we, waddr => scene.addr, wdata => scene.color);

  draw_pattern : entity work.test_pattern
    port map (clk => CLK100MHZ, rst => rst, frame_start => frame_start,
              swap => pattern.swap, we => pattern.we, waddr => pattern.addr, wdata => pattern.color);

  shown <= pattern when show_pattern = '1' else scene;

  frames : entity work.framebuffer
    port map (clk => CLK100MHZ, rst => rst, swap => shown.swap, we => shown.we, waddr => shown.addr,
              wdata => shown.color, raddr => raddr, rdata => rdata);

  display : entity work.scanout
    port map (clk => CLK100MHZ, rst => rst, pixel_tick => pixel_tick, x => x, y => y,
              active => active, hsync => hsync, vsync => vsync, raddr => raddr, rdata => rdata,
              vga_r => VGA_R, vga_g => VGA_G, vga_b => VGA_B, vga_hs => VGA_HS, vga_vs => VGA_VS);
end architecture;
