-- Small helpers shared by all testbenches.
library ieee;
use ieee.std_logic_1164.all;
use std.env.finish;

package tb_pkg is
  constant CLK_PERIOD : time := 10 ns;  -- 100 MHz, like the board

  -- Every testbench must end with this. The test runner looks for the text it
  -- prints, so a testbench that hangs or stops early counts as failed.
  procedure finish_test;

  procedure check(condition : boolean; message : string);
  procedure check_equal(actual, expected : integer; message : string);
  procedure check_equal(actual, expected : std_logic_vector; message : string);
end package;

package body tb_pkg is
  procedure finish_test is
  begin
    report "TEST DONE";
    finish;
  end procedure;

  procedure check(condition : boolean; message : string) is
  begin
    assert condition report "CHECK FAILED: " & message severity failure;
  end procedure;

  procedure check_equal(actual, expected : integer; message : string) is
  begin
    check(actual = expected, message & ": got " & integer'image(actual)
          & ", expected " & integer'image(expected));
  end procedure;

  procedure check_equal(actual, expected : std_logic_vector; message : string) is
  begin
    check(actual = expected, message & ": got " & to_hstring(actual)
          & ", expected " & to_hstring(expected));
  end procedure;
end package body;
