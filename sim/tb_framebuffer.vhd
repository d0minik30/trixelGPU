-- Draws two full frames through the double frame buffer and saves what is
-- visible after each swap. tb_framebuffer.py compares the images with Python.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.trixel_pkg.all;
use work.tb_pkg.all;
use work.image_pkg.all;

entity tb_framebuffer is
end entity;

architecture sim of tb_framebuffer is
  constant LATENCY : positive := 2;  -- clocks from read address to colour

  signal clk   : std_logic := '0';
  signal rst   : std_logic := '1';
  signal swap  : std_logic := '0';
  signal we    : std_logic := '0';
  signal waddr : pixel_addr_t := (others => '0');
  signal wdata : color_t := (others => '0');
  signal raddr : pixel_addr_t := (others => '0');
  signal rdata : color_t;

  -- Red grows to the right, green grows downwards, blue shrinks to the right.
  -- A white border and a white box near the top left show if the picture is
  -- shifted, cut off or mirrored.
  function picture(x, y : natural) return color_t is
    constant RED   : natural := x / 20;
    constant GREEN : natural := y / 15;
  begin
    if x = 0 or y = 0 or x = SCREEN_W - 1 or y = SCREEN_H - 1
       or (x >= 10 and x < 40 and y >= 10 and y < 30) then
      return x"FFF";
    end if;
    return std_logic_vector(to_unsigned(RED, 4)) & std_logic_vector(to_unsigned(GREEN, 4))
           & std_logic_vector(to_unsigned(15 - RED, 4));
  end function;
begin
  clk <= not clk after CLK_PERIOD / 2;

  dut : entity work.framebuffer
    port map (clk => clk, rst => rst, swap => swap, we => we, waddr => waddr,
              wdata => wdata, raddr => raddr, rdata => rdata);

  stimulus : process
    variable seen : image_t(0 to SCREEN_PIXELS - 1);

    procedure tick is
    begin
      wait until rising_edge(clk);
      wait for 1 ns;
    end procedure;

    procedure pulse_swap is
    begin
      swap <= '1';
      tick;
      swap <= '0';
    end procedure;

    -- In every clock: write one pixel of a new picture into the hidden buffer
    -- and read one pixel of the visible one into 'seen'. The writing is one pixel
    -- ahead, so a write that reached the visible buffer would be seen.
    procedure draw_and_look(inverted : boolean) is
      variable color : color_t;
      variable ahead : natural;
    begin
      for i in 0 to SCREEN_PIXELS + LATENCY - 1 loop
        if i < SCREEN_PIXELS then
          ahead := (i + 1) mod SCREEN_PIXELS;
          color := picture(ahead mod SCREEN_W, ahead / SCREEN_W);
          if inverted then
            color := not color;
          end if;
          we    <= '1';
          waddr <= to_unsigned(ahead, waddr'length);
          wdata <= color;
          raddr <= to_unsigned(i, raddr'length);
        else
          we <= '0';
        end if;
        tick;
        if i >= LATENCY - 1 and i - (LATENCY - 1) < SCREEN_PIXELS then
          seen(i - (LATENCY - 1)) := rdata;
        end if;
      end loop;
    end procedure;
  begin
    tick;
    rst <= '0';

    draw_and_look(inverted => false);
    for i in seen'range loop
      check_equal(seen(i), x"000", "before the first swap the screen is black");
    end loop;

    pulse_swap;
    draw_and_look(inverted => true);
    save_ppm("frame_0.ppm", seen, SCREEN_W);

    pulse_swap;
    draw_and_look(inverted => false);
    save_ppm("frame_1.ppm", seen, SCREEN_W);

    -- A read that is under way during a swap still gives the old picture; the
    -- next one gives the new picture. Pixel (0, 0) is black now, white after.
    raddr <= to_unsigned(0, raddr'length);
    pulse_swap;
    tick;
    check_equal(rdata, x"000", "read started together with the swap");
    tick;
    check_equal(rdata, x"FFF", "read started one clock after the swap");

    -- Reset shows the first buffer again, whichever one was visible.
    rst <= '1';
    tick;
    rst <= '0';
    tick;
    tick;
    check_equal(rdata, x"000", "after reset, buffer A is visible");

    finish_test;
  end process;
end architecture;
