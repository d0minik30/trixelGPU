-- Clears the screen and draws the pixels of pixels_N.txt, for two frames. The second
-- one shows that nothing is left of the first. tb_depth_test.py compares with Python.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
use work.trixel_pkg.all;
use work.tb_pkg.all;
use work.image_pkg.all;

entity tb_depth_test is
end entity;

architecture sim of tb_depth_test is
  signal clk   : std_logic := '0';
  signal rst   : std_logic := '1';
  signal clear, clear_done, valid, busy : std_logic := '0';
  signal x     : pixel_x_t := (others => '0');
  signal y     : pixel_y_t := (others => '0');
  signal depth : depth_t := (others => '0');
  signal color : color_t := x"000";
  signal we    : std_logic;
  signal waddr : pixel_addr_t;
  signal wdata : color_t;

  type frame_t is protected
    procedure put(address : natural; value : color_t);
    procedure save(name : string);
  end protected;
  type frame_t is protected body
    variable pixels : image_t(0 to SCREEN_PIXELS - 1) := (others => x"F0F");
    procedure put(address : natural; value : color_t) is
    begin
      pixels(address) := value;
    end procedure;
    procedure save(name : string) is
    begin
      save_ppm(name, pixels, SCREEN_W);
    end procedure;
  end protected body;
  shared variable frame : frame_t;
begin
  clk <= not clk after CLK_PERIOD / 2;

  dut : entity work.depth_test
    port map (clk => clk, rst => rst, clear => clear, clear_done => clear_done,
              valid => valid, x => x, y => y, depth => depth, color => color, busy => busy,
              we => we, waddr => waddr, wdata => wdata);

  collect : process (clk)
  begin
    if falling_edge(clk) and we = '1' then
      frame.put(to_integer(waddr), wdata);
    end if;
  end process;

  stimulus : process
    variable clocks : natural;

    procedure tick is
    begin
      wait until rising_edge(clk);
      wait for 1 ns;
    end procedure;

    procedure draw(name : string) is
      file pixels : text open read_mode is name;
      variable row : line;
      variable a, b, c, d, pause : integer;
    begin
      while not endfile(pixels) loop
        readline(pixels, row);
        read(row, a); read(row, b); read(row, c); read(row, d); read(row, pause);
        valid <= '0';
        for i in 1 to pause loop
          tick;
        end loop;
        valid <= '1';
        x     <= to_unsigned(a, x'length);
        y     <= to_unsigned(b, y'length);
        depth <= to_unsigned(c, 16);
        color <= std_logic_vector(to_unsigned(d, 12));
        tick;
      end loop;
      valid <= '0';
    end procedure;
  begin
    tick;
    rst <= '0';
    tick;
    check(we = '0' and busy = '0' and clear_done = '0', "quiet at the start");
    for i in 0 to 1 loop
      clear  <= '1';
      clocks := 0;
      loop
        tick;
        clear  <= '0';
        clocks := clocks + 1;
        exit when clear_done = '1';
        check(clocks <= SCREEN_PIXELS + 10, "clearing never ends");
      end loop;
      draw("pixels_" & integer'image(i) & ".txt");

      -- Once it is not busy any more, everything has been written.
      check(busy = '1', "busy with the last pixel");
      clocks := 0;
      while busy = '1' loop
        tick;
        clocks := clocks + 1;
        check(clocks < 10, "always busy");
      end loop;
      frame.save("frame_" & integer'image(i) & ".ppm");
      for k in 1 to 10 loop
        check(we = '0', "a write after the end of busy");
        tick;
      end loop;
    end loop;
    finish_test;
  end process;
end architecture;
