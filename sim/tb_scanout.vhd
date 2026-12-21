-- Shows one stored picture on the simulated monitor.
-- tb_scanout.py checks that it is the stored picture, doubled in both directions.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.trixel_pkg.all;
use work.tb_pkg.all;

entity tb_scanout is
end entity;

architecture sim of tb_scanout is
  signal clk : std_logic := '0';
  signal rst : std_logic := '1';
  signal pixel_tick, active, hsync, vsync : std_logic;
  signal x, y : unsigned(9 downto 0);
  signal raddr : pixel_addr_t;
  signal rdata, ram_out, stored : color_t := (others => '0');
  signal vga_r, vga_g, vga_b : std_logic_vector(3 downto 0);
  signal vga_hs, vga_vs : std_logic;
  signal frames, stray : natural;
begin
  clk <= not clk after CLK_PERIOD / 2;

  timing : entity work.vga_timing
    port map (clk => clk, rst => rst, pixel_tick => pixel_tick, x => x, y => y,
              active => active, hsync => hsync, vsync => vsync, frame_start => open);

  dut : entity work.scanout
    port map (clk => clk, rst => rst, pixel_tick => pixel_tick, x => x, y => y,
              active => active, hsync => hsync, vsync => vsync,
              raddr => raddr, rdata => rdata,
              vga_r => vga_r, vga_g => vga_g, vga_b => vga_b, vga_hs => vga_hs, vga_vs => vga_vs);

  monitor : entity work.vga_monitor
    port map (r => vga_r, g => vga_g, b => vga_b, hsync => vga_hs, vsync => vga_vs,
              frames => frames, stray => stray);

  -- Stands in for the frame buffer: same delay, and a colour that depends on
  -- the address. It is never black, so a wrongly blanked pixel is noticed.
  look_up : process (raddr)
  begin
    check(to_integer(raddr) < SCREEN_PIXELS, "read address is inside the frame buffer");
    stored <= std_logic_vector(to_unsigned((to_integer(raddr) * 7) mod 4095 + 1, 12));
  end process;

  memory : process (clk)
  begin
    if rising_edge(clk) then
      ram_out <= stored;
      rdata   <= ram_out;
    end if;
  end process;

  stimulus : process
  begin
    wait for 5 * CLK_PERIOD;
    rst <= '0';
    wait until frames = 1 for 40 ms;
    check_equal(frames, 1, "the monitor receives a picture");
    -- Stay until the next line would begin, to see the gap after the picture.
    wait for 64 us;
    check_equal(stray, 0, "colour pins are black outside the picture");
    finish_test;
  end process;
end architecture;
