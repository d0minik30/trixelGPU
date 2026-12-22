-- Fills one triangle: walks through its bounding box row by row, one pixel per
-- clock, and outputs the pixels that lie inside.
--
-- 'value' says for each of the three sides whether the current pixel is on the
-- inner side (zero or more). A step to the right adds step_x. For the next row,
-- 'row_value' remembers the values at the start of the current one. The depth is
-- carried along in the same way.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.trixel_pkg.all;

entity tri_raster is
  port (
    clk   : in  std_logic;
    rst   : in  std_logic;
    start : in  std_logic;  -- only while no triangle is being filled
    setup : in  setup_t;    -- must stay the same until done, like 'plane'
    plane : in  depth_plane_t;
    valid : out std_logic;
    x     : out pixel_x_t;
    y     : out pixel_y_t;
    depth : out depth_t;
    done  : out std_logic   -- one clock, together with the last pixel of the box
  );
end entity;

architecture rtl of tri_raster is
  type values_t is array (0 to 2) of signed(35 downto 0);
  signal value, row_value : values_t := (others => (others => '0'));
  signal sum, row_sum : depth_sum_t := (others => '0');
  signal pos_x   : pixel_x_t := (others => '0');
  signal pos_y   : pixel_y_t := (others => '0');
  signal running : std_logic := '0';
  signal inside  : std_logic;
begin
  -- The top bit of a signed number is '1' if it is negative.
  inside <= not (value(0)(35) or value(1)(35) or value(2)(35));

  process (clk)
  begin
    if rising_edge(clk) then
      valid <= running and inside;
      done  <= '0';

      if running = '1' then
        x <= pos_x;
        y <= pos_y;
        depth <= sum(27 downto 12);  -- without the 12 fraction bits
        if pos_x /= setup.x1 then
          pos_x <= pos_x + 1;
          for i in 0 to 2 loop
            value(i) <= value(i) + setup.edges(i).step_x;
          end loop;
          sum <= sum + plane.step_x;
        else
          pos_x <= setup.x0;
          pos_y <= pos_y + 1;
          for i in 0 to 2 loop
            value(i)     <= row_value(i) + setup.edges(i).step_y;
            row_value(i) <= row_value(i) + setup.edges(i).step_y;
          end loop;
          sum     <= row_sum + plane.step_y;
          row_sum <= row_sum + plane.step_y;
          if pos_y = setup.y1 then
            running <= '0';
            done    <= '1';
          end if;
        end if;
      elsif start = '1' then
        running <= '1';
        pos_x   <= setup.x0;
        pos_y   <= setup.y0;
        for i in 0 to 2 loop
          value(i)     <= setup.edges(i).value;
          row_value(i) <= setup.edges(i).value;
        end loop;
        sum     <= plane.value;
        row_sum <= plane.value;
      end if;

      if rst = '1' then
        running <= '0';
        valid   <= '0';
        done    <= '0';
      end if;
    end if;
  end process;
end architecture;
