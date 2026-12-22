-- Presses a button that bounces, like a real one: for some milliseconds its contacts
-- open and close many times. Here 50 clocks count as stable.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use ieee.math_real.all;
use work.tb_pkg.all;

entity tb_debounce is
end entity;

architecture sim of tb_debounce is
  constant STABLE : positive := 50;
  signal clk     : std_logic := '0';
  signal rst     : std_logic := '1';
  signal button  : std_logic := '0';
  signal pressed : std_logic;
  signal presses : natural := 0;
begin
  clk <= not clk after CLK_PERIOD / 2;

  dut : entity work.debounce
    generic map (STABLE => STABLE)
    port map (clk => clk, rst => rst, button => button, pressed => pressed);

  -- Counts clocks, so a pulse that lasts two clocks counts twice.
  count : process (clk)
  begin
    if rising_edge(clk) and pressed = '1' then
      presses <= presses + 1;
    end if;
  end process;

  stimulus : process
    variable seed1, seed2 : positive := 7;
    variable before : natural;

    impure function random(low, high : natural) return natural is
      variable r : real;
    begin
      uniform(seed1, seed2, r);
      return low + natural(floor(r * real(high - low + 1)));
    end function;

    -- Ends with the button at 'level'. The times do not fit the clock on purpose.
    procedure bounce(level : std_logic) is
    begin
      for i in 1 to random(3, 15) loop
        button <= level;
        wait for random(3, 45) * 7.3 ns;
        button <= not level;
        wait for random(3, 45) * 7.3 ns;
      end loop;
      button <= level;
    end procedure;
  begin
    wait for 5 * CLK_PERIOD;
    rst <= '0';
    wait for 200 * CLK_PERIOD;
    check_equal(presses, 0, "nothing happens on its own");

    for i in 1 to 40 loop
      before := presses;
      bounce('1');
      wait for (STABLE - 5) * CLK_PERIOD;
      check_equal(presses, before, "not before the button is stable");
      wait for 10 * CLK_PERIOD;
      check_equal(presses, before + 1, "one press, right after it is stable");
      wait for random(100, 1000) * CLK_PERIOD;
      check_equal(presses, before + 1, "holding the button is still one press");
      bounce('0');
      wait for 200 * CLK_PERIOD;
      check_equal(presses, before + 1, "letting go is not a press");
    end loop;

    -- Glitches that are a little too short
    before := presses;
    for i in 1 to 20 loop
      button <= '1';
      wait for (STABLE - 2) * CLK_PERIOD;
      button <= '0';
      wait for random(1, 80) * CLK_PERIOD;
    end loop;
    check_equal(presses, before, "a glitch is not a press");

    -- Held down during a reset: counts when it has been stable for long enough.
    button <= '1';
    rst    <= '1';
    wait for 200 * CLK_PERIOD;
    check_equal(presses, before, "nothing during a reset");
    rst <= '0';
    wait for 200 * CLK_PERIOD;
    check_equal(presses, before + 1, "still held after the reset");
    finish_test;
  end process;
end architecture;
