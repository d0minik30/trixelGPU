-- Collects one frame of the colour wheel and saves it as an image.
-- tb_wheel_demo.py compares it with Python, once filled and once as wireframe.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.trixel_pkg.all;
use work.tb_pkg.all;
use work.image_pkg.all;

entity tb_wheel_demo is
  generic (
    WIREFRAME : natural := 0
  );
end entity;

architecture sim of tb_wheel_demo is
  constant FRAME_CLOCKS : positive := 180_000;  -- far less than the 1,680,000 available
  constant MODE : std_logic := std_logic'val(std_logic'pos('0') + WIREFRAME);

  signal clk         : std_logic := '0';
  signal rst         : std_logic := '1';
  signal frame_start : std_logic := '0';
  signal wire        : std_logic := '0';
  signal swap, we    : std_logic;
  signal waddr       : pixel_addr_t;
  signal wdata       : color_t;
begin
  clk <= not clk after CLK_PERIOD / 2;

  dut : entity work.wheel_demo
    port map (clk => clk, rst => rst, frame_start => frame_start, wireframe => wire,
              swap => swap, we => we, waddr => waddr, wdata => wdata);

  stimulus : process
    variable frame : image_t(0 to SCREEN_PIXELS - 1) := (others => x"F0F");

    procedure tick is
    begin
      wait until rising_edge(clk);
      wait for 1 ns;
    end procedure;
  begin
    tick;
    rst <= '0';
    tick;
    check(we = '0' and swap = '0', "must wait for the first frame_start");

    frame_start <= '1';
    wire        <= MODE;
    tick;
    check(swap = '0', "there is no finished frame to show yet");
    for i in 1 to FRAME_CLOCKS loop
      -- Neither the switch nor another frame_start may disturb the frame, both
      -- while clearing (until about 76,800) and while drawing triangles.
      frame_start <= '1' when i = 5000 or i = 78_000 else '0';
      wire        <= not MODE;
      tick;
      if swap = '1' then
        check(false, "an unfinished frame was shown");
      end if;
      if we = '1' then
        frame(to_integer(waddr)) := wdata;
      end if;
    end loop;
    check(we = '0', "the frame is finished in time");

    frame_start <= '1';
    tick;
    check(swap = '1', "the finished frame is shown at the next frame_start");
    check(we = '0', "a write during the swap would hit the visible buffer");
    save_ppm("wheel.ppm", frame, SCREEN_W);
    finish_test;
  end process;
end architecture;
