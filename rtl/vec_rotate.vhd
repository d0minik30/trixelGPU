-- Turns one point or direction: multiplies it with the rotation matrix.
--
--   result.x = row 0 of the matrix * vector = m00 * x + m01 * y + m02 * z
--   and the same with row 1 for y and row 2 for z
--
-- Three multipliers do one row per clock.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.trixel_pkg.all;

entity vec_rotate is
  port (
    clk    : in  std_logic;
    rst    : in  std_logic;
    start  : in  std_logic;  -- only while no vector is being turned
    matrix : in  matrix_t;   -- must stay the same until done
    vector : in  vector_t;
    result : out rotated_t;  -- stays until the next start
    done   : out std_logic   -- one clock
  );
end entity;

architecture rtl of vec_rotate is
  signal running : std_logic := '0';
  signal step    : natural range 0 to 4 := 0;
  signal v       : vector_t;
  signal row     : vector_t;

  signal product_x, product_y, product_z : signed(31 downto 0);  -- Q4.28
  signal sum     : signed(33 downto 0);
  signal rounded : signed(17 downto 0);                          -- Q4.14
begin
  row     <= matrix(step) when step <= 2 else matrix(0);
  rounded <= resize(shift_right(sum, 14), 18);

  process (clk)
  begin
    if rising_edge(clk) then
      done <= '0';

      if running = '1' then
        step <= step + 1 when step < 4 else 0;

        -- Rows 0..2 pass through here in steps 0..2,
        product_x <= row.x * v.x;
        product_y <= row.y * v.y;
        product_z <= row.z * v.z;
        -- one step later here (the extra half rounds to the nearest),
        sum <= resize(product_x, 34) + product_y + product_z + 2 ** 13;
        -- and in steps 2..4 they are finished.
        case step is
          when 2 => result.x <= rounded;
          when 3 => result.y <= rounded;
          when 4 => result.z <= rounded;
                    running  <= '0';
                    done     <= '1';
          when others => null;
        end case;
      elsif start = '1' then
        running <= '1';
        step    <= 0;
        v       <= vector;
      end if;

      if rst = '1' then
        running <= '0';
        done    <= '0';
      end if;
    end if;
  end process;
end architecture;
