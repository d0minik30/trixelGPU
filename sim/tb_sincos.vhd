-- Reads the whole table, one angle per clock. tb_sincos.py compares it with Python.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
use work.trixel_pkg.all;
use work.tb_pkg.all;

entity tb_sincos is
end entity;

architecture sim of tb_sincos is
  signal clk   : std_logic := '0';
  signal angle : angle_t := (others => '0');
  signal sine, cosine : signed(15 downto 0);
begin
  clk <= not clk after CLK_PERIOD / 2;

  dut : entity work.sincos
    port map (clk => clk, angle => angle, sine => sine, cosine => cosine);

  stimulus : process
    file results : text open write_mode is "results.txt";
    variable row : line;
  begin
    for i in 0 to 1023 loop
      -- The lowest 6 bits must not matter.
      angle <= to_unsigned(i * 64 + i mod 64, angle'length);
      wait until rising_edge(clk);
      wait for 1 ns;
      write(row, integer'image(to_integer(sine)) & " " & integer'image(to_integer(cosine)));
      writeline(results, row);
    end loop;
    finish_test;
  end process;
end architecture;
