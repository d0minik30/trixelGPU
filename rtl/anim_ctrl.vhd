-- Turns the model a little further for every picture, and lets the buttons change how
-- fast. An arrow button pushes the front of the model in its direction. The button in
-- the middle stops everything and starts it again.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.trixel_pkg.all;

entity anim_ctrl is
  port (
    clk         : in  std_logic;
    rst         : in  std_logic;
    frame_start : in  std_logic;
    pressed     : in  buttons_t;  -- one clock per press
    -- The angles of the next picture. The renderer takes them during frame_start.
    pitch       : out angle_t;
    yaw         : out angle_t
  );
end entity;

architecture rtl of anim_ctrl is
  constant FIRST_PITCH : angle_t := x"1000";
  constant FIRST_YAW   : angle_t := x"1800";

  -- Speeds are steps per picture, and 65,536 steps are a full turn. At 59.5 pictures per
  -- second, 256 means one turn in 4.3 seconds.
  subtype speed_t is signed(11 downto 0);
  constant FIRST_PITCH_SPEED : speed_t := to_signed(128, 12);
  constant FIRST_YAW_SPEED   : speed_t := to_signed(256, 12);
  constant PRESS   : positive := 128;   -- how much one press changes
  constant FASTEST : positive := 1024;  -- one turn in 1.1 seconds

  signal shown_pitch : angle_t := FIRST_PITCH;
  signal shown_yaw   : angle_t := FIRST_YAW;
  signal pitch_speed : speed_t := FIRST_PITCH_SPEED;
  signal yaw_speed   : speed_t := FIRST_YAW_SPEED;
  signal paused      : std_logic := '0';

  function next_angle(angle : angle_t; speed : speed_t; stop : std_logic) return angle_t is
  begin
    if stop = '1' then
      return angle;
    end if;
    return angle + unsigned(resize(speed, angle_t'length));  -- wraps around after a full turn
  end function;

  function next_speed(speed : speed_t; more, less : std_logic) return speed_t is
  begin
    if more = '1' and speed < FASTEST then
      return speed + PRESS;
    elsif less = '1' and speed > -FASTEST then
      return speed - PRESS;
    end if;
    return speed;
  end function;
begin
  pitch <= next_angle(shown_pitch, pitch_speed, paused);
  yaw   <= next_angle(shown_yaw, yaw_speed, paused);

  process (clk)
  begin
    if rising_edge(clk) then
      if frame_start = '1' then
        shown_pitch <= pitch;
        shown_yaw   <= yaw;
      end if;

      -- A larger pitch moves the front down, a larger yaw moves it to the right.
      pitch_speed <= next_speed(pitch_speed, more => pressed.down, less => pressed.up);
      yaw_speed   <= next_speed(yaw_speed, more => pressed.right, less => pressed.left);
      paused      <= paused xor pressed.center;

      if rst = '1' then
        shown_pitch <= FIRST_PITCH;
        shown_yaw   <= FIRST_YAW;
        pitch_speed <= FIRST_PITCH_SPEED;
        yaw_speed   <= FIRST_YAW_SPEED;
        paused      <= '0';
      end if;
    end if;
  end process;
end architecture;
