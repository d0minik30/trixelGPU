-- Reads the visible frame buffer and drives the VGA pins.
--
-- The stored picture is 320x240 and the screen 640x480, so every stored pixel is
-- shown twice in a row and every line twice: simply drop the lowest bit of x and y.
--
-- A pixel lasts four clocks, which is exactly enough time to fetch its colour:
--   clock 1   the address is stored here
--   clock 2   block RAM
--   clock 3   register at the frame buffer output
--   clock 4   the colour is stored in the output register
-- So everything reaches the pins one pixel late. The sync signals are delayed by
-- the same one pixel, and the picture stays in place.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.trixel_pkg.all;

entity scanout is
  port (
    clk        : in  std_logic;
    rst        : in  std_logic;
    -- from vga_timing
    pixel_tick : in  std_logic;
    x          : in  unsigned(9 downto 0);
    y          : in  unsigned(9 downto 0);
    active     : in  std_logic;
    hsync      : in  std_logic;
    vsync      : in  std_logic;
    -- frame buffer, answers two clocks after the address
    raddr      : out pixel_addr_t;
    rdata      : in  color_t;
    -- to the VGA connector
    vga_r      : out std_logic_vector(3 downto 0);
    vga_g      : out std_logic_vector(3 downto 0);
    vga_b      : out std_logic_vector(3 downto 0);
    vga_hs     : out std_logic;
    vga_vs     : out std_logic
  );
end entity;

architecture rtl of scanout is
  signal row     : unsigned(7 downto 0);
  signal col     : unsigned(8 downto 0);
  signal address : pixel_addr_t;
begin
  row <= y(8 downto 1);  -- 0..239 while active
  col <= x(9 downto 1);  -- 0..319 while active

  -- row * 320 + col, using 320 = 256 + 64
  address <= resize(row & x"00", address'length) + (row & "000000") + col;

  process (clk)
  begin
    if rising_edge(clk) then
      -- Outside the picture the address keeps its value, because x and y would
      -- point behind the frame buffer.
      if active = '1' then
        raddr <= address;
      end if;

      if pixel_tick = '1' then
        vga_r  <= rdata(11 downto 8) when active = '1' else x"0";
        vga_g  <= rdata(7 downto 4)  when active = '1' else x"0";
        vga_b  <= rdata(3 downto 0)  when active = '1' else x"0";
        vga_hs <= hsync;
        vga_vs <= vsync;
      end if;

      if rst = '1' then
        raddr  <= (others => '0');
        vga_r  <= x"0";
        vga_g  <= x"0";
        vga_b  <= x"0";
        vga_hs <= '1';
        vga_vs <= '1';
      end if;
    end if;
  end process;
end architecture;
