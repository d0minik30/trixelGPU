-- Measures the VGA timing from the outside, against the published numbers for
-- 640x480 at 60 Hz. The expected values are written out on purpose, not taken
-- from the design.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.tb_pkg.all;

entity tb_vga_timing is
end entity;

architecture sim of tb_vga_timing is
  signal clk : std_logic := '0';
  signal rst : std_logic := '1';

  -- One clock per pixel, to measure whole frames quickly
  signal tick, active, hsync, vsync, frame_start : std_logic;
  signal x, y : unsigned(9 downto 0);

  -- Four clocks per pixel, as on the board
  signal tick4, frame_start4 : std_logic;
  signal x4 : unsigned(9 downto 0);
begin
  clk <= not clk after CLK_PERIOD / 2;

  dut : entity work.vga_timing
    generic map (CLKS_PER_PIXEL => 1)
    port map (clk => clk, rst => rst, pixel_tick => tick, x => x, y => y,
              active => active, hsync => hsync, vsync => vsync, frame_start => frame_start);

  dut4 : entity work.vga_timing
    port map (clk => clk, rst => rst, pixel_tick => tick4, x => x4, y => open,
              active => open, hsync => open, vsync => open, frame_start => frame_start4);

  stimulus : process
    variable was_x : unsigned(9 downto 0);

    procedure tick_clk is
    begin
      wait until rising_edge(clk);
      wait for 1 ns;
    end procedure;
  begin
    tick_clk;
    tick_clk;
    rst <= '0';

    -- Drawing should be able to begin right after reset.
    check(frame_start = '1', "frame_start right after reset");
    check(frame_start4 = '1', "frame_start right after reset, 4 clocks per pixel");

    -- Find the first pixel of the picture, then walk through two whole frames.
    -- The position is counted here and compared with every output.
    for i in 0 to 800 * 525 loop
      exit when active = '1';
      check(i < 800 * 525, "the picture never starts");
      tick_clk;
    end loop;

    for frame in 1 to 2 loop
      for line in 0 to 524 loop
        for col in 0 to 799 loop
          if to_integer(x) /= col or to_integer(y) /= line then
            check(false, "position is " & integer'image(to_integer(x)) & "," & integer'image(to_integer(y))
                  & " instead of " & integer'image(col) & "," & integer'image(line));
          end if;
          -- 640 visible, 16 front porch, 96 sync, 48 back porch
          -- 480 visible, 10 front porch,  2 sync, 33 back porch; sync is low
          if (active = '1') /= (col < 640 and line < 480) then
            check(false, "active wrong at column " & integer'image(col) & " line " & integer'image(line));
          end if;
          if (hsync = '0') /= (col >= 656 and col < 752) then
            check(false, "hsync wrong at column " & integer'image(col) & " line " & integer'image(line));
          end if;
          if (vsync = '0') /= (line = 490 or line = 491) then
            check(false, "vsync wrong at column " & integer'image(col) & " line " & integer'image(line));
          end if;
          if (frame_start = '1') /= (line = 480 and col = 0) then
            check(false, "frame_start wrong at column " & integer'image(col) & " line " & integer'image(line));
          end if;
          tick_clk;
        end loop;
      end loop;
    end loop;

    -- Board setting: x advances every 4th clock, exactly at the tick, and
    -- frame_start lasts one clock, not one pixel.
    rst <= '1';
    tick_clk;
    rst <= '0';
    for i in 0 to 39 loop
      check((frame_start4 = '1') = (i = 0), "frame_start must last one clock");
      check((tick4 = '1') = (i mod 4 = 3), "pixel_tick must come every 4th clock");
      check_equal(to_integer(x4), i / 4, "x with 4 clocks per pixel");
      tick_clk;
    end loop;

    -- Reset in the middle of a line starts over.
    rst <= '1';
    tick_clk;
    check_equal(to_integer(x4), 0, "x after a reset in the middle of a line");
    finish_test;
  end process;
end architecture;
