-- Collects the pixels that the test pattern writes and saves them as images.
-- tb_test_pattern.py compares them with the Python reference.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.trixel_pkg.all;
use work.tb_pkg.all;
use work.image_pkg.all;

entity tb_test_pattern is
end entity;

architecture sim of tb_test_pattern is
  signal clk : std_logic := '0';
  signal rst : std_logic := '1';

  -- Unit 0 moves the box by 1 pixel per frame like on the board. Unit 1 jumps
  -- straight to the right edge (304), to test the way back without 304 frames.
  type addr_array_t is array (0 to 1) of pixel_addr_t;
  type color_array_t is array (0 to 1) of color_t;
  signal frame_start, swap, we : std_logic_vector(0 to 1) := "00";
  signal waddr : addr_array_t;
  signal wdata : color_array_t;
begin
  clk <= not clk after CLK_PERIOD / 2;

  dut : entity work.test_pattern
    port map (clk => clk, rst => rst, frame_start => frame_start(0), swap => swap(0),
              we => we(0), waddr => waddr(0), wdata => wdata(0));

  dut_jump : entity work.test_pattern
    generic map (BOX_STEP => 304)
    port map (clk => clk, rst => rst, frame_start => frame_start(1), swap => swap(1),
              we => we(1), waddr => waddr(1), wdata => wdata(1));

  stimulus : process
    variable frame : image_t(0 to SCREEN_PIXELS - 1);

    procedure tick is
    begin
      wait until rising_edge(clk);
      wait for 1 ns;
    end procedure;

    -- Ask for a frame, collect it and save it. 'shown' says whether the frame
    -- drawn before this one must be shown now (swap).
    procedure run_frame(unit : natural; shown : std_logic; file_name : string) is
    begin
      frame_start(unit) <= '1';
      tick;
      frame_start(unit) <= '0';
      check(swap(unit) = shown, file_name & ": wrong swap at the start of the frame");
      check(we(unit) = '0', file_name & ": write during the swap would hit the visible buffer");

      for i in 0 to SCREEN_PIXELS - 1 loop
        -- Another frame_start arrives while this frame is still being drawn.
        frame_start(unit) <= '1' when i = 1000 else '0';
        tick;
        if we(unit) /= '1' or to_integer(waddr(unit)) /= i then
          check(false, file_name & ": pixel " & integer'image(i) & " was not written in time");
        end if;
        if swap(unit) /= '0' then
          check(false, file_name & ": an unfinished frame was shown");
        end if;
        frame(i) := wdata(unit);
      end loop;
      for i in 1 to 100 loop
        tick;
        check(we(unit) = '0' and swap(unit) = '0', file_name & ": must wait for the next frame_start");
      end loop;
      save_ppm(file_name, frame, SCREEN_W);
    end procedure;
  begin
    tick;
    rst <= '0';
    tick;
    check(we(0) = '0' and swap(0) = '0', "must wait for the first frame_start");

    run_frame(0, '0', "box_0.ppm");      -- nothing to show yet
    run_frame(0, '1', "box_1.ppm");
    run_frame(1, '0', "jump_0.ppm");
    run_frame(1, '1', "jump_304.ppm");
    run_frame(1, '1', "jump_back.ppm");
    finish_test;
  end process;
end architecture;
