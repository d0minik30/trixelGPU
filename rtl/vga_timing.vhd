-- Counts through the VGA picture: 640x480 at 60 Hz (59.52 Hz with 25 MHz pixels).
--
-- The screen is drawn line by line. Each line has 640 visible pixels and a gap,
-- the picture has 480 visible lines and a gap. The sync pulses lie inside the
-- gaps and tell the monitor when a line and a picture begin.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity vga_timing is
  generic (
    CLKS_PER_PIXEL : positive := 4  -- 100 MHz / 4 = 25 MHz
  );
  port (
    clk         : in  std_logic;
    rst         : in  std_logic;
    pixel_tick  : out std_logic;             -- high in the last clock of every pixel
    x           : out unsigned(9 downto 0);  -- 0..799, visible below 640
    y           : out unsigned(9 downto 0);  -- 0..524, visible below 480
    active      : out std_logic;             -- the pixel is visible
    hsync       : out std_logic;             -- both syncs are active low
    vsync       : out std_logic;
    frame_start : out std_logic              -- one clock, when the vertical gap begins
  );
end entity;

architecture rtl of vga_timing is
  constant H_VISIBLE    : natural := 640;
  constant H_SYNC_START : natural := H_VISIBLE + 16;     -- front porch
  constant H_SYNC_END   : natural := H_SYNC_START + 96;  -- sync pulse
  constant H_TOTAL      : natural := H_SYNC_END + 48;    -- back porch

  constant V_VISIBLE    : natural := 480;
  constant V_SYNC_START : natural := V_VISIBLE + 10;
  constant V_SYNC_END   : natural := V_SYNC_START + 2;
  constant V_TOTAL      : natural := V_SYNC_END + 33;

  signal clk_count : natural range 0 to CLKS_PER_PIXEL - 1 := 0;
  signal col       : natural range 0 to H_TOTAL - 1 := 0;
  signal row       : natural range 0 to V_TOTAL - 1 := V_VISIBLE;
begin
  pixel_tick <= '1' when clk_count = CLKS_PER_PIXEL - 1 else '0';

  x      <= to_unsigned(col, x'length);
  y      <= to_unsigned(row, y'length);
  active <= '1' when col < H_VISIBLE and row < V_VISIBLE else '0';
  hsync  <= '0' when col >= H_SYNC_START and col < H_SYNC_END else '1';
  vsync  <= '0' when row >= V_SYNC_START and row < V_SYNC_END else '1';

  process (clk)
  begin
    if rising_edge(clk) then
      frame_start <= '0';

      if pixel_tick = '1' then
        clk_count <= 0;
        if col < H_TOTAL - 1 then
          col <= col + 1;
        else
          col <= 0;
          row <= 0 when row = V_TOTAL - 1 else row + 1;
          if row = V_VISIBLE - 1 then
            frame_start <= '1';
          end if;
        end if;
      else
        clk_count <= clk_count + 1;
      end if;

      -- Begin in the vertical gap, so that drawing can start right away.
      if rst = '1' then
        clk_count   <= 0;
        col         <= 0;
        row         <= V_VISIBLE;
        frame_start <= '1';
      end if;
    end if;
  end process;
end architecture;
