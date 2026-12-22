-- Top level for the Digilent Nexys A7-100T. The port names are Digilent's.
--
-- Stage 2: the test pattern draws into the hidden frame buffer while the visible
-- one is sent to the monitor.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.trixel_pkg.all;

entity trixel_top is
  port (
    CLK100MHZ  : in  std_logic;
    CPU_RESETN : in  std_logic;  -- red button, low while pressed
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

  signal swap, we : std_logic;
  signal waddr, raddr : pixel_addr_t;
  signal wdata, rdata : color_t;
begin
  process (CLK100MHZ)
  begin
    if rising_edge(CLK100MHZ) then
      rst_sync <= rst_sync(0) & not CPU_RESETN;
    end if;
  end process;
  rst <= rst_sync(1);

  timing : entity work.vga_timing
    port map (clk => CLK100MHZ, rst => rst, pixel_tick => pixel_tick, x => x, y => y,
              active => active, hsync => hsync, vsync => vsync, frame_start => frame_start);

  drawing : entity work.test_pattern
    port map (clk => CLK100MHZ, rst => rst, frame_start => frame_start, swap => swap,
              we => we, waddr => waddr, wdata => wdata);

  frames : entity work.framebuffer
    port map (clk => CLK100MHZ, rst => rst, swap => swap, we => we, waddr => waddr,
              wdata => wdata, raddr => raddr, rdata => rdata);

  display : entity work.scanout
    port map (clk => CLK100MHZ, rst => rst, pixel_tick => pixel_tick, x => x, y => y,
              active => active, hsync => hsync, vsync => vsync, raddr => raddr, rdata => rdata,
              vga_r => VGA_R, vga_g => VGA_G, vga_b => VGA_B, vga_hs => VGA_HS, vga_vs => VGA_VS);
end architecture;
