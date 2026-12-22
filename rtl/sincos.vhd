-- Sine and cosine from a table with 1,024 entries, one clock after the angle.
--
-- The cosine is the sine a quarter turn later, so one table is enough. It is read at
-- two places at the same time, and a block RAM has exactly two ports.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use ieee.math_real.all;
use work.trixel_pkg.all;

entity sincos is
  port (
    clk    : in  std_logic;
    angle  : in  angle_t;
    sine   : out signed(15 downto 0);  -- Q2.14
    cosine : out signed(15 downto 0)
  );
end entity;

architecture rtl of sincos is
  subtype index_t is unsigned(9 downto 0);
  type table_t is array (0 to 1023) of signed(15 downto 0);

  -- math_real only runs while the design is being built. The FPGA gets the finished
  -- table and never calculates with real numbers.
  function make_table return table_t is
    variable result : table_t;
  begin
    for i in table_t'range loop
      result(i) := to_signed(integer(round(sin(MATH_2_PI * real(i) / 1024.0) * 16384.0)), 16);
    end loop;
    return result;
  end function;

  constant TABLE : table_t := make_table;
  attribute rom_style : string;
  attribute rom_style of TABLE : constant is "block";

  signal sine_index, cosine_index : index_t;
begin
  sine_index   <= angle(15 downto 6);
  cosine_index <= sine_index + 256;

  process (clk)
  begin
    if rising_edge(clk) then
      sine   <= TABLE(to_integer(sine_index));
      cosine <= TABLE(to_integer(cosine_index));
    end if;
  end process;
end architecture;
