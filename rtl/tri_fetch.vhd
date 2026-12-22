-- Collects what is needed to draw one triangle. The triangle itself only has the
-- numbers of its three vertices, so their projected positions are read one by one.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.trixel_pkg.all;

entity tri_fetch is
  port (
    clk          : in  std_logic;
    rst          : in  std_logic;
    start        : in  std_logic;  -- only while no triangle is being fetched
    indices      : in  vertex_indices_t;  -- must stay the same until done
    vertex_index : out vertex_index_t;
    vertex       : in  projected_t;  -- one clock after vertex_index
    corners      : out corners_t;    -- these three stay until the next start
    depths       : out depths_t;
    drawable     : out std_logic;    -- no corner is too close to the camera
    done         : out std_logic     -- one clock
  );
end entity;

architecture rtl of tri_fetch is
  signal running : std_logic := '0';
  signal step    : natural range 0 to 3 := 0;
begin
  vertex_index <= indices(step) when step <= 2 else indices(0);

  process (clk)
  begin
    if rising_edge(clk) then
      done <= '0';

      if running = '1' then
        step <= step + 1 when step < 3 else 0;
        if step >= 1 then  -- the vertex asked for in the step before
          corners(step - 1) <= vertex.at;
          depths(step - 1)  <= vertex.depth;
          if vertex.too_close = '1' then
            drawable <= '0';
          end if;
        end if;
        if step = 3 then
          running <= '0';
          done    <= '1';
        end if;
      elsif start = '1' then
        running  <= '1';
        step     <= 0;
        drawable <= '1';
      end if;

      if rst = '1' then
        running <= '0';
        done    <= '0';
      end if;
    end if;
  end process;
end architecture;
