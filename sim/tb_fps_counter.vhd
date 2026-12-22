-- Sends a known number of pictures per second. The "second" only has 1,000 clocks here.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.trixel_pkg.all;
use work.tb_pkg.all;

entity tb_fps_counter is
end entity;

architecture sim of tb_fps_counter is
  constant SECOND : positive := 1000;
  signal clk : std_logic := '0';
  signal rst : std_logic := '1';
  signal new_picture : std_logic := '0';
  signal tens, ones  : digit_t;
begin
  clk <= not clk after CLK_PERIOD / 2;

  dut : entity work.fps_counter
    generic map (SECOND => SECOND)
    port map (clk => clk, rst => rst, new_picture => new_picture, tens => tens, ones => ones);

  stimulus : process
    variable before : natural := 0;

    procedure tick is
    begin
      wait until rising_edge(clk);
      wait for 1 ns;
    end procedure;

    impure function shown return natural is
    begin
      return to_integer(tens) * 10 + to_integer(ones);
    end function;

    -- One second with 'count' pictures, the first one after 'first' clocks. The number
    -- must appear when the second is over, and not change before.
    procedure one_second(count, first, distance, expected : natural) is
      variable sent : natural := 0;
    begin
      for i in 0 to SECOND - 1 loop
        new_picture <= '0';
        if i >= first and (i - first) mod distance = 0 and sent < count then
          new_picture <= '1';
          sent := sent + 1;
        end if;
        tick;
        if i < SECOND - 1 then
          check_equal(shown, before, "the number stays for the whole second");
        end if;
      end loop;
      new_picture <= '0';
      check_equal(sent, count, "the testbench sent all pictures");
      check_equal(shown, expected, "after " & integer'image(count) & " pictures");
      before := expected;
    end procedure;
  begin
    tick;
    check_equal(shown, 0, "nothing is known yet");
    rst <= '0';

    one_second(60, 5, 16, 60);
    one_second(59, 0, 17, 59);
    one_second(0, 0, 1, 0);
    one_second(1, 500, 1, 1);
    one_second(9, 0, 100, 9);
    one_second(10, 0, 99, 10);
    one_second(99, 3, 10, 99);
    one_second(100, 3, 9, 99);  -- cannot show more
    one_second(990, 0, 1, 99);

    -- A picture in the very last clock belongs to the next second, but is not lost.
    one_second(1, SECOND - 1, 1, 0);
    one_second(3, 10, 10, 4);

    rst <= '1';
    tick;
    check_equal(shown, 0, "after a reset");
    finish_test;
  end process;
end architecture;
