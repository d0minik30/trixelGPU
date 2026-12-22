-- Sends the triangles of triangles.txt through the setup and writes the results.
-- tb_tri_setup.py makes the list and compares every value with Python.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
use work.trixel_pkg.all;
use work.tb_pkg.all;

entity tb_tri_setup is
end entity;

architecture sim of tb_tri_setup is
  constant NOWHERE : corners_t := (others => (x => x"5555", y => x"AAAA"));
  signal clk     : std_logic := '0';
  signal rst     : std_logic := '1';
  signal start   : std_logic := '0';
  signal corners : corners_t := NOWHERE;
  signal done, visible : std_logic;
  signal setup   : setup_t;
  signal double_area : signed(35 downto 0);
begin
  clk <= not clk after CLK_PERIOD / 2;

  dut : entity work.tri_setup
    port map (clk => clk, rst => rst, start => start, corners => corners,
              done => done, visible => visible, setup => setup, double_area => double_area);

  stimulus : process
    file triangles : text open read_mode is "triangles.txt";
    file results   : text open write_mode is "results.txt";
    variable row : line;
    variable a, b : integer;
    variable clocks : natural;

    procedure tick is
    begin
      wait until rising_edge(clk);
      wait for 1 ns;
    end procedure;

    procedure put(value : signed) is
    begin
      write(row, to_hstring(std_logic_vector(value)) & " ");
    end procedure;
  begin
    tick;
    rst <= '0';
    while not endfile(triangles) loop
      readline(triangles, row);
      for i in 0 to 2 loop
        read(row, a);
        read(row, b);
        corners(i) <= (x => to_signed(a, 16), y => to_signed(b, 16));
      end loop;
      start  <= '1';
      clocks := 0;
      loop
        tick;
        start   <= '0';
        corners <= NOWHERE;  -- only has to be valid together with start
        exit when done = '1';
        clocks := clocks + 1;
        check(clocks < 100, "the setup never ends");
      end loop;

      write(row, std_logic'image(visible)(2) & " "
            & integer'image(to_integer(setup.x0)) & " " & integer'image(to_integer(setup.x1)) & " "
            & integer'image(to_integer(setup.y0)) & " " & integer'image(to_integer(setup.y1)) & " ");
      for i in 0 to 2 loop
        put(setup.edges(i).value);
        put(setup.edges(i).step_x);
        put(setup.edges(i).step_y);
      end loop;
      put(double_area);
      writeline(results, row);
    end loop;
    finish_test;
  end process;
end architecture;
