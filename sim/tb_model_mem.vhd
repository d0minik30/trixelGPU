-- Reads the model the memory starts with, then writes one that fills the memory
-- completely and reads that back. tb_model_mem.py compares both with Python.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
use work.trixel_pkg.all;
use work.tb_pkg.all;

entity tb_model_mem is
end entity;

architecture sim of tb_model_mem is
  signal clk   : std_logic := '0';
  signal load  : model_write_t := (NO_WRITE, (others => '0'), (others => '0'));
  signal vertex_index   : vertex_index_t := (others => '0');
  signal vertex         : vector_t;
  signal triangle_index : triangle_index_t := (others => '0');
  signal triangle       : triangle_t;
  signal vertex_count, no_vertices   : vertex_count_t;
  signal triangle_count, no_triangles : triangle_count_t;
begin
  clk <= not clk after CLK_PERIOD / 2;

  dut : entity work.model_mem
    generic map (MODEL => "cube")
    port map (clk => clk, load => load, vertex_index => vertex_index, vertex => vertex,
              triangle_index => triangle_index, triangle => triangle,
              vertex_count => vertex_count, triangle_count => triangle_count);

  without_file : entity work.model_mem
    port map (clk => clk, load => (NO_WRITE, (others => '0'), (others => '0')),
              vertex_index => (others => '0'), vertex => open,
              triangle_index => (others => '0'), triangle => open,
              vertex_count => no_vertices, triangle_count => no_triangles);

  stimulus : process
    procedure tick is
    begin
      wait until rising_edge(clk);
      wait for 1 ns;
    end procedure;

    procedure read_back(name : string) is
      file results : text open write_mode is name;
      variable row : line;
    begin
      write(row, integer'image(to_integer(vertex_count)) & " " & integer'image(to_integer(triangle_count)));
      writeline(results, row);
      for i in 0 to to_integer(vertex_count) - 1 loop
        vertex_index <= to_unsigned(i, vertex_index_t'length);
        tick;
        write(row, integer'image(to_integer(vertex.x)) & " " & integer'image(to_integer(vertex.y))
              & " " & integer'image(to_integer(vertex.z)));
        writeline(results, row);
      end loop;
      for i in 0 to to_integer(triangle_count) - 1 loop
        triangle_index <= to_unsigned(i, triangle_index_t'length);
        tick;
        for corner in 0 to 2 loop
          write(row, integer'image(to_integer(triangle.corners(corner))) & " ");
        end loop;
        write(row, integer'image(to_integer(unsigned(triangle.color)))
              & " " & integer'image(to_integer(triangle.normal.x))
              & " " & integer'image(to_integer(triangle.normal.y))
              & " " & integer'image(to_integer(triangle.normal.z)));
        writeline(results, row);
      end loop;
    end procedure;

    procedure load_file(name : string; kind : model_write_kind_t; width, count : positive) is
      file source : text open read_mode is name;
      variable row  : line;
      variable word : std_logic_vector(width - 1 downto 0);
    begin
      for i in 0 to count - 1 loop
        readline(source, row);
        read(row, word);
        load <= (kind, to_unsigned(i, triangle_index_t'length), std_logic_vector(resize(unsigned(word), 72)));
        tick;
      end loop;
      load.kind <= NO_WRITE;
    end procedure;
  begin
    tick;
    check(no_vertices = 0 and no_triangles = 0, "without a file the model is empty");
    read_back("cube.txt");

    load_file("biggest_vertices.mem", WRITE_VERTEX, 48, 1024);
    load_file("biggest_triangles.mem", WRITE_TRIANGLE, 72, 2048);
    tick;
    check(vertex_count = 8 and triangle_count = 12, "only WRITE_COUNTS changes the counts");
    load <= (WRITE_COUNTS, (others => '0'),
              std_logic_vector(shift_left(to_unsigned(2048, 72), 16) + 1024));
    tick;
    load.kind <= NO_WRITE;
    read_back("biggest.txt");
    finish_test;
  end process;
end architecture;
