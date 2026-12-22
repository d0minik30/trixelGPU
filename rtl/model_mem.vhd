-- Holds the 3D model that is drawn: its vertices and its triangles.
--
-- The model comes from two files when the FPGA is configured (see model/mesh.py):
--   <MODEL>_vertices.mem and <MODEL>_triangles.mem, one line for each
-- After that, the port 'load' can replace it with any other model.
--
-- There is no reset on purpose: the reset button must not delete a loaded model.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
use work.trixel_pkg.all;

entity model_mem is
  generic (
    MODEL : string := ""  -- start of the file names; without it the memory is empty
  );
  port (
    clk            : in  std_logic;
    load           : in  model_write_t;
    vertex_index   : in  vertex_index_t;
    vertex         : out vector_t;    -- one clock after vertex_index
    triangle_index : in  triangle_index_t;
    triangle       : out triangle_t;  -- one clock after triangle_index
    vertex_count   : out vertex_count_t;
    triangle_count : out triangle_count_t
  );
end entity;

architecture rtl of model_mem is
  function file_name(kind : string) return string is
  begin
    if MODEL'length = 0 then
      return "";
    end if;
    return MODEL & kind;
  end function;

  constant VERTEX_FILE   : string := file_name("_vertices.mem");
  constant TRIANGLE_FILE : string := file_name("_triangles.mem");

  -- Runs only while the design is being built
  impure function lines_in(name : string) return natural is
    file source     : text;
    variable row    : line;
    variable result : natural := 0;
  begin
    if name'length > 0 then
      file_open(source, name, read_mode);
      while not endfile(source) loop
        readline(source, row);
        result := result + 1;
      end loop;
      file_close(source);
    end if;
    return result;
  end function;

  signal vertices  : vertex_count_t   := to_unsigned(lines_in(VERTEX_FILE), vertex_count_t'length);
  signal triangles : triangle_count_t := to_unsigned(lines_in(TRIANGLE_FILE), triangle_count_t'length);

  signal vertex_we, triangle_we : std_logic;
  signal vertex_word   : std_logic_vector(47 downto 0);
  signal triangle_word : std_logic_vector(71 downto 0);
begin
  vertex_we   <= '1' when load.kind = WRITE_VERTEX else '0';
  triangle_we <= '1' when load.kind = WRITE_TRIANGLE else '0';

  vertex_ram : entity work.ram_sdp
    generic map (DEPTH => MAX_VERTICES, WIDTH => 48, INIT_FILE => VERTEX_FILE)
    port map (clk => clk, we => vertex_we, waddr => load.index(vertex_index_t'range),
              wdata => load.data(47 downto 0), raddr => vertex_index, rdata => vertex_word);

  triangle_ram : entity work.ram_sdp
    generic map (DEPTH => MAX_TRIANGLES, WIDTH => 72, INIT_FILE => TRIANGLE_FILE)
    port map (clk => clk, we => triangle_we, waddr => load.index,
              wdata => load.data, raddr => triangle_index, rdata => triangle_word);

  process (clk)
  begin
    if rising_edge(clk) then
      if load.kind = WRITE_COUNTS then
        vertices  <= unsigned(load.data(vertex_count_t'range));
        triangles <= unsigned(load.data(16 + triangle_count_t'high downto 16));
      end if;
    end if;
  end process;
  vertex_count   <= vertices;
  triangle_count <= triangles;

  vertex <= (x => signed(vertex_word(47 downto 32)),
             y => signed(vertex_word(31 downto 16)),
             z => signed(vertex_word(15 downto 0)));

  triangle <= (corners => (unsigned(triangle_word(71 downto 62)),
                           unsigned(triangle_word(61 downto 52)),
                           unsigned(triangle_word(51 downto 42))),
               color   => triangle_word(41 downto 30),
               normal  => (x => signed(triangle_word(29 downto 20)),
                           y => signed(triangle_word(19 downto 10)),
                           z => signed(triangle_word(9 downto 0))));
end architecture;
