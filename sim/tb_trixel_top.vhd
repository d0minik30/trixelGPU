-- The whole design, seen only through its pins: a simulated monitor is plugged
-- into the VGA connector. tb_trixel_top.py compares its pictures with Python.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.tb_pkg.all;

entity tb_trixel_top is
  generic (
    SWITCHES : natural := 0
  );
end entity;

architecture sim of tb_trixel_top is
  signal clk    : std_logic := '0';
  signal resetn : std_logic := '1';  -- not pressed: it must start by itself
  signal switches_up : std_logic_vector(1 downto 0) := std_logic_vector(to_unsigned(SWITCHES, 2));
  signal vga_r, vga_g, vga_b : std_logic_vector(3 downto 0);
  signal vga_hs, vga_vs : std_logic;
  signal frames, stray : natural;
begin
  clk <= not clk after CLK_PERIOD / 2;

  dut : entity work.trixel_top
    generic map (MODEL => "model")
    port map (CLK100MHZ => clk, CPU_RESETN => resetn, SW => switches_up,
              VGA_R => vga_r, VGA_G => vga_g, VGA_B => vga_b,
              VGA_HS => vga_hs, VGA_VS => vga_vs);

  monitor : entity work.vga_monitor
    port map (r => vga_r, g => vga_g, b => vga_b, hsync => vga_hs, vsync => vga_vs,
              frames => frames, stray => stray);

  stimulus : process
  begin
    -- Picture 0 is black, because nothing was drawn before it. Picture 1 is the
    -- first one that went through the frame buffer.
    wait until frames = 2 for 40 ms;
    check_equal(frames, 2, "the monitor receives two pictures");
    check_equal(stray, 0, "colour pins are black outside the picture");

    -- The reset button stops the picture and both sync pulses.
    wait until vga_vs = '0' for 1 ms;
    check(vga_vs = '0', "vertical sync before the reset");
    resetn <= '0';
    wait for 10 * CLK_PERIOD;
    check(vga_hs = '1' and vga_vs = '1', "sync pins are idle during reset");
    check_equal(vga_r & vga_g & vga_b, x"000", "colour pins are black during reset");
    finish_test;
  end process;
end architecture;
