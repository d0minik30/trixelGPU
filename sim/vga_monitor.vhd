-- A simulated 640x480 VGA monitor. Like a real one it sees only the five VGA
-- signals: it waits for the sync pulses and then samples the colours by time.
-- It knows nothing about the design, so a wrong sync pulse or a late colour
-- gives a shifted picture, just as on a real screen.
--
-- Every complete picture is saved as <FILE_PREFIX><number>.ppm.
library ieee;
use ieee.std_logic_1164.all;
use work.trixel_pkg.all;
use work.image_pkg.all;

entity vga_monitor is
  generic (
    FILE_PREFIX : string := "screen_"
  );
  port (
    r, g, b : in  std_logic_vector(3 downto 0);
    hsync   : in  std_logic;
    vsync   : in  std_logic;
    frames  : out natural := 0;  -- pictures saved so far
    -- How often a colour was seen outside the picture. Real monitors measure
    -- their black level there, so this must stay 0.
    stray   : out natural := 0
  );
end entity;

architecture sim of vga_monitor is
  constant PIXEL  : time := 40 ns;  -- 25 MHz
  constant MARGIN : time := 5 ns;

  signal locked  : boolean := false;
  signal visible : boolean := false;
begin
  capture : process
    variable picture : image_t(0 to 640 * 480 - 1);
  begin
    wait until falling_edge(vsync);
    locked <= true;
    -- 2 sync lines and 33 back porch lines lie before the first visible line.
    for i in 1 to 34 loop
      wait until falling_edge(hsync);
    end loop;

    for row in 0 to 479 loop
      wait until falling_edge(hsync);
      -- 96 pixels sync and 48 back porch, then sample in the middle of each pixel
      wait for 144 * PIXEL - MARGIN;
      visible <= true;
      wait for MARGIN + PIXEL / 2;
      for col in 0 to 639 loop
        picture(row * 640 + col) := r & g & b;
        if col < 639 then
          wait for PIXEL;
        end if;
      end loop;
      wait for PIXEL / 2 + MARGIN;
      visible <= false;
    end loop;

    save_ppm(FILE_PREFIX & integer'image(frames) & ".ppm", picture, 640);
    frames <= frames + 1;
  end process;

  watch_gaps : process (r, g, b, visible)
  begin
    if locked and not visible and (r & g & b) /= x"000" then
      stray <= stray + 1;
    end if;
  end process;
end architecture;
