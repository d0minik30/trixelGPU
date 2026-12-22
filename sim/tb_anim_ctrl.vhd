-- Presses buttons and checks how far the model turns from picture to picture.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.trixel_pkg.all;
use work.tb_pkg.all;

entity tb_anim_ctrl is
end entity;

architecture sim of tb_anim_ctrl is
  constant NONE : buttons_t := (others => '0');
  signal clk : std_logic := '0';
  signal rst : std_logic := '1';
  signal frame_start : std_logic := '0';
  signal pressed     : buttons_t := NONE;
  signal pitch, yaw  : angle_t;
begin
  clk <= not clk after CLK_PERIOD / 2;

  dut : entity work.anim_ctrl
    port map (clk => clk, rst => rst, frame_start => frame_start, pressed => pressed,
              pitch => pitch, yaw => yaw);

  stimulus : process
    -- Steps per picture: 65,536 is a full turn.
    constant STEP    : positive := 128;
    constant FASTEST : positive := 1024;
    variable expected_pitch : angle_t := x"1000";
    variable expected_yaw   : angle_t := x"1800";

    procedure tick is
    begin
      wait until rising_edge(clk);
      wait for 1 ns;
    end procedure;

    procedure press(button : buttons_t; times : positive := 1) is
    begin
      for i in 1 to times loop
        pressed <= button;
        tick;
        pressed <= NONE;
        tick;
      end loop;
    end procedure;

    -- Pictures must follow each other with exactly these two steps.
    procedure expect_speed(pitch_speed, yaw_speed : integer; message : string; pictures : positive := 5) is
    begin
      for i in 1 to pictures loop
        expected_pitch := expected_pitch + unsigned(to_signed(pitch_speed, 16));
        expected_yaw   := expected_yaw + unsigned(to_signed(yaw_speed, 16));
        frame_start <= '1';
        wait for 1 ns;  -- the renderer takes the angles in this clock
        check_equal(to_integer(pitch), to_integer(expected_pitch), message & ": pitch");
        check_equal(to_integer(yaw), to_integer(expected_yaw), message & ": yaw");
        tick;
        frame_start <= '0';
        for clocks in 1 to 3 loop  -- nothing moves between two pictures
          tick;
        end loop;
      end loop;
    end procedure;

    constant UP     : buttons_t := (up => '1', others => '0');
    constant DOWN   : buttons_t := (down => '1', others => '0');
    constant LEFT   : buttons_t := (left => '1', others => '0');
    constant RIGHT  : buttons_t := (right => '1', others => '0');
    constant CENTER : buttons_t := (center => '1', others => '0');
  begin
    tick;
    rst <= '0';
    tick;
    -- 600 pictures are more than one full turn, so both angles wrap around.
    expect_speed(128, 256, "speed after power-up", pictures => 600);

    press(DOWN);
    expect_speed(128 + STEP, 256, "down");
    press(UP, 3);
    expect_speed(128 - 2 * STEP, 256, "up");
    press(RIGHT, 2);
    expect_speed(128 - 2 * STEP, 256 + 2 * STEP, "right");
    press(LEFT, 5);
    expect_speed(128 - 2 * STEP, 256 - 3 * STEP, "left");

    press(DOWN, 30);
    press(LEFT, 30);
    expect_speed(FASTEST, -FASTEST, "fastest down and left", pictures => 100);
    press(UP);
    press(RIGHT);
    expect_speed(FASTEST - STEP, STEP - FASTEST, "one press back from the fastest");
    press(UP, 30);
    press(RIGHT, 30);
    expect_speed(-FASTEST, FASTEST, "fastest up and right", pictures => 100);

    press(CENTER);
    expect_speed(0, 0, "paused");
    press(LEFT);
    expect_speed(0, 0, "still paused after another button");
    press(CENTER);
    expect_speed(-FASTEST, FASTEST - STEP, "goes on with the new speed");

    press(CENTER);
    rst <= '1';
    tick;
    rst <= '0';
    expected_pitch := x"1000";
    expected_yaw   := x"1800";
    expect_speed(128, 256, "everything starts again after a reset");
    finish_test;
  end process;
end architecture;
