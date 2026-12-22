-- Tests the simple dual-port RAM: one write port, one read port.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.util_pkg.all;
use work.trixel_pkg.all;
use work.tb_pkg.all;

entity tb_ram_sdp is
end entity;

architecture sim of tb_ram_sdp is
  constant DEPTH : positive := 100;  -- not a power of two, like the frame buffer
  constant WIDTH : positive := 12;

  signal clk   : std_logic := '0';
  signal we    : std_logic := '0';
  signal waddr : unsigned(addr_bits(DEPTH) - 1 downto 0) := (others => '0');
  signal raddr : unsigned(addr_bits(DEPTH) - 1 downto 0) := (others => '0');
  signal wdata : std_logic_vector(WIDTH - 1 downto 0) := (others => '0');
  signal rdata : std_logic_vector(WIDTH - 1 downto 0);
  signal from_file : std_logic_vector(WIDTH - 1 downto 0);

  -- A different value for every address, so mixed-up addresses are noticed.
  function pattern(addr : natural) return std_logic_vector is
  begin
    return std_logic_vector(to_unsigned((addr * 37 + 5) mod 2 ** WIDTH, WIDTH));
  end function;
begin
  clk <= not clk after CLK_PERIOD / 2;

  dut : entity work.ram_sdp
    generic map (DEPTH => DEPTH, WIDTH => WIDTH)
    port map (clk => clk, we => we, waddr => waddr, wdata => wdata,
              raddr => raddr, rdata => rdata);

  -- The file has lines for the first 10 addresses only.
  with_file : entity work.ram_sdp
    generic map (DEPTH => DEPTH, WIDTH => WIDTH, INIT_FILE => "first_10.mem")
    port map (clk => clk, we => '0', waddr => waddr, wdata => wdata,
              raddr => raddr, rdata => from_file);

  stimulus : process
    procedure tick is
    begin
      wait until rising_edge(clk);
      wait for 1 ns;  -- look at the outputs just after the clock edge
    end procedure;

    procedure write(addr : natural; value : std_logic_vector) is
    begin
      we    <= '1';
      waddr <= to_unsigned(addr, waddr'length);
      wdata <= value;
      tick;
      we <= '0';
    end procedure;
  begin
    check_equal(addr_bits(1), 1, "addr_bits(1)");
    check_equal(addr_bits(256), 8, "addr_bits(256)");
    check_equal(addr_bits(257), 9, "addr_bits(257)");
    check_equal(addr_bits(SCREEN_PIXELS), 17, "addr_bits(76800)");

    -- Contents from a file, and zero after its last line
    for i in 0 to DEPTH - 1 loop
      raddr <= to_unsigned(i, raddr'length);
      tick;
      check_equal(rdata, x"000", "empty at the start");
      if i < 10 then
        check_equal(from_file, pattern(i), "from the file");
      else
        check_equal(from_file, x"000", "after the end of the file");
      end if;
    end loop;

    -- Fill everything, then read it back with a new address on every clock.
    -- The data must appear exactly one clock after its address.
    for i in 0 to DEPTH - 1 loop
      write(i, pattern(i));
    end loop;
    for i in 0 to DEPTH - 1 loop
      raddr <= to_unsigned(i, raddr'length);
      tick;
      check_equal(rdata, pattern(i), "read back address " & integer'image(i));
    end loop;

    -- With write enable low, nothing may change.
    waddr <= to_unsigned(7, waddr'length);
    wdata <= x"FFF";
    raddr <= to_unsigned(7, raddr'length);
    tick;
    tick;
    check_equal(rdata, pattern(7), "write enable low");

    -- Writing one address while reading another disturbs neither.
    raddr <= to_unsigned(DEPTH - 1, raddr'length);
    write(0, x"ABC");
    check_equal(rdata, pattern(DEPTH - 1), "read during write to another address");
    raddr <= to_unsigned(0, raddr'length);
    tick;
    check_equal(rdata, x"ABC", "first address after the write");

    -- Reading and writing the same address in the same clock gives the old
    -- value first and the new value one clock later.
    raddr <= to_unsigned(50, raddr'length);
    write(50, x"123");
    check_equal(rdata, pattern(50), "same address, same clock");
    tick;
    check_equal(rdata, x"123", "same address, one clock later");

    finish_test;
  end process;
end architecture;
