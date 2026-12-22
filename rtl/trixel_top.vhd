-- Top level for the Digilent Nexys A7-100T. The port names are Digilent's.
--
-- Stage 3: a colour wheel made of triangles, or the test pattern, is drawn into the
-- hidden frame buffer while the visible one is sent to the monitor.
--
--   switch 0   wireframe
--   switch 1   test pattern
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.trixel_pkg.all;

entity trixel_top is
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
  signal wheel, pattern, shown : drawing_t;
  signal show_pattern : std_logic := '0';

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
      end if;
    end if;
  end process;
  rst <= rst_sync(1);

  timing : entity work.vga_timing
    port map (clk => CLK100MHZ, rst => rst, pixel_tick => pixel_tick, x => x, y => y,
              active => active, hsync => hsync, vsync => vsync, frame_start => frame_start);

  draw_wheel : entity work.wheel_demo
    port map (clk => CLK100MHZ, rst => rst, frame_start => frame_start, wireframe => sw_sync(0),
              swap => wheel.swap, we => wheel.we, waddr => wheel.addr, wdata => wheel.color);

  draw_pattern : entity work.test_pattern
    port map (clk => CLK100MHZ, rst => rst, frame_start => frame_start,
              swap => pattern.swap, we => pattern.we, waddr => pattern.addr, wdata => pattern.color);

  shown <= pattern when show_pattern = '1' else wheel;

  frames : entity work.framebuffer
    port map (clk => CLK100MHZ, rst => rst, swap => shown.swap, we => shown.we, waddr => shown.addr,
              wdata => shown.color, raddr => raddr, rdata => rdata);

  display : entity work.scanout
    port map (clk => CLK100MHZ, rst => rst, pixel_tick => pixel_tick, x => x, y => y,
              active => active, hsync => hsync, vsync => vsync, raddr => raddr, rdata => rdata,
              vga_r => VGA_R, vga_g => VGA_G, vga_b => VGA_B, vga_hs => VGA_HS, vga_vs => VGA_VS);
end architecture;
