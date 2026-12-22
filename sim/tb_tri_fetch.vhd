-- Fetches triangles from a small memory of projected vertices, in which every value
-- follows from the number of the vertex. Vertex 7 is too close to the camera.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.trixel_pkg.all;
use work.tb_pkg.all;

entity tb_tri_fetch is
end entity;

architecture sim of tb_tri_fetch is
  signal clk   : std_logic := '0';
  signal rst   : std_logic := '1';
  signal start : std_logic := '0';
  signal indices      : vertex_indices_t := (others => (others => '0'));
  signal vertex_index : vertex_index_t;
  signal vertex       : projected_t;
  signal corners      : corners_t;
  signal depths       : depths_t;
  signal drawable, done : std_logic;

  function vertex_number(i : natural) return projected_t is
    variable result : projected_t;
  begin
    result.at        := (x => to_signed(100 + 3 * i, 16), y => to_signed(-50 - 7 * i, 16));
    result.depth     := to_unsigned(9000 + i, 16);
    result.too_close := '1' when i = 7 else '0';
    return result;
  end function;
begin
  clk <= not clk after CLK_PERIOD / 2;

  dut : entity work.tri_fetch
    port map (clk => clk, rst => rst, start => start, indices => indices,
              vertex_index => vertex_index, vertex => vertex, corners => corners,
              depths => depths, drawable => drawable, done => done);

  memory : process (clk)
  begin
    if rising_edge(clk) then
      vertex <= vertex_number(to_integer(vertex_index));
    end if;
  end process;

  stimulus : process
    procedure tick is
    begin
      wait until rising_edge(clk);
      wait for 1 ns;
    end procedure;

    procedure fetch(a, b, c : natural; expect_drawable : std_logic) is
      type numbers_t is array (0 to 2) of natural;
      constant NUMBERS : numbers_t := (a, b, c);
      variable clocks : natural := 0;
    begin
      for i in 0 to 2 loop
        indices(i) <= to_unsigned(NUMBERS(i), vertex_index_t'length);
      end loop;
      start <= '1';
      loop
        tick;
        start  <= '0';
        clocks := clocks + 1;
        exit when done = '1';
        check(clocks < 20, "the triangle is never fetched");
      end loop;
      check(drawable = expect_drawable, "drawable");
      for i in 0 to 2 loop
        check(corners(i) = vertex_number(NUMBERS(i)).at, "position of corner " & integer'image(i));
        check(depths(i) = vertex_number(NUMBERS(i)).depth, "depth of corner " & integer'image(i));
      end loop;
    end procedure;
  begin
    tick;
    rst <= '0';
    fetch(1, 2, 3, '1');
    fetch(1023, 0, 512, '1');
    fetch(7, 1, 2, '0');
    fetch(4, 4, 4, '1');  -- directly after one that is not drawable
    fetch(1, 7, 2, '0');
    fetch(1, 2, 7, '0');
    fetch(3, 2, 1, '1');
    tick;
    check(done = '0', "done lasts one clock");
    check(corners(0) = vertex_number(3).at, "the result stays");
    finish_test;
  end process;
end architecture;
