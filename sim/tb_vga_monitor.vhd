-- Tests the simulated monitor with a signal made here, without the design.
-- A second monitor gets the colours one pixel late and must notice it.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.tb_pkg.all;

entity tb_vga_monitor is
end entity;

architecture sim of tb_vga_monitor is
  signal rgb, rgb_late : std_logic_vector(11 downto 0) := (others => '0');
  signal hsync, vsync  : std_logic := '1';
  signal frames, frames_late, stray, stray_late : natural;
begin
  good : entity work.vga_monitor
    generic map (FILE_PREFIX => "good_")
    port map (r => rgb(11 downto 8), g => rgb(7 downto 4), b => rgb(3 downto 0),
              hsync => hsync, vsync => vsync, frames => frames, stray => stray);

  rgb_late <= transport rgb after 40 ns;
  late : entity work.vga_monitor
    generic map (FILE_PREFIX => "late_")
    port map (r => rgb_late(11 downto 8), g => rgb_late(7 downto 4), b => rgb_late(3 downto 0),
              hsync => hsync, vsync => vsync, frames => frames_late, stray => stray_late);

  stimulus : process
    variable line : natural := 480;  -- begin in the vertical gap
  begin
    for i in 1 to 525 + 5 loop
      for col in 0 to 799 loop
        hsync <= '0' when col >= 656 and col < 752 else '1';
        vsync <= '0' when line = 490 or line = 491 else '1';
        if col < 640 and line < 480 then
          -- neighbouring pixels always differ; never black
          rgb <= std_logic_vector(to_unsigned((col * 5 + line * 3) mod 4095 + 1, 12));
        else
          rgb <= x"000";
        end if;
        wait for 40 ns;
      end loop;
      line := (line + 1) mod 525;
    end loop;

    check_equal(frames, 1, "one complete picture");
    check_equal(stray, 0, "a correct signal has no colour outside the picture");
    check(stray_late > 0, "a late signal has colour outside the picture");
    finish_test;
  end process;
end architecture;
