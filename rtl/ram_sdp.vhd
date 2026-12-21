-- Simple dual-port RAM: one write port and one read port on the same clock.
-- Written in the style that Vivado turns into block RAM.
--
-- The data appears one clock after its address. Reading an address in the same
-- clock as it is written gives the old value.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.trixel_pkg.all;

entity ram_sdp is
  generic (
    DEPTH : positive := 1024;
    WIDTH : positive := 16
  );
  port (
    clk   : in  std_logic;
    we    : in  std_logic;
    waddr : in  unsigned(addr_bits(DEPTH) - 1 downto 0);
    wdata : in  std_logic_vector(WIDTH - 1 downto 0);
    raddr : in  unsigned(addr_bits(DEPTH) - 1 downto 0);
    rdata : out std_logic_vector(WIDTH - 1 downto 0)
  );
end entity;

architecture rtl of ram_sdp is
  type memory_t is array (0 to DEPTH - 1) of std_logic_vector(WIDTH - 1 downto 0);
  signal memory : memory_t := (others => (others => '0'));

  attribute ram_style : string;
  attribute ram_style of memory : signal is "block";
begin
  process (clk)
  begin
    if rising_edge(clk) then
      if we = '1' then
        memory(to_integer(waddr)) <= wdata;
      end if;
      rdata <= memory(to_integer(raddr));
    end if;
  end process;
end architecture;
