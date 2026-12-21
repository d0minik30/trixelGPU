-- Saves a small known image. tb_image_pkg.py checks that Python reads the same.
library ieee;
use ieee.std_logic_1164.all;
use work.tb_pkg.all;
use work.image_pkg.all;

entity tb_image_pkg is
end entity;

architecture sim of tb_image_pkg is
begin
  process
    -- 3 wide, 2 high; every channel value is different where possible
    constant SMALL : image_t(0 to 5) := (x"000", x"F00", x"0F0", x"00F", x"123", x"FED");
  begin
    save_ppm("small.ppm", SMALL, 3);
    finish_test;
  end process;
end architecture;
