-- Double frame buffer: one picture is shown while the next one is drawn.
--
-- Writes always go to the hidden buffer, reads always come from the visible
-- one. A one-clock pulse on 'swap' exchanges them, which takes no time because
-- nothing is copied: only the bit 'front' changes.
--
-- The colour appears two clocks after its address: one for the block RAM and
-- one register after choosing the buffer, which keeps the path short.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.trixel_pkg.all;

entity framebuffer is
  port (
    clk   : in  std_logic;
    rst   : in  std_logic;  -- shows buffer A; the stored pictures are kept
    swap  : in  std_logic;
    we    : in  std_logic;
    waddr : in  pixel_addr_t;
    wdata : in  color_t;
    raddr : in  pixel_addr_t;
    rdata : out color_t
  );
end entity;

architecture rtl of framebuffer is
  signal front      : std_logic := '0';  -- visible buffer: '0' = A, '1' = B
  signal front_read : std_logic := '0';  -- 'front' when the address was given
  signal we_a, we_b       : std_logic;
  signal rdata_a, rdata_b : color_t;
begin
  we_a <= we and front;
  we_b <= we and not front;

  buffer_a : entity work.ram_sdp
    generic map (DEPTH => SCREEN_PIXELS, WIDTH => color_t'length)
    port map (clk => clk, we => we_a, waddr => waddr, wdata => wdata,
              raddr => raddr, rdata => rdata_a);

  buffer_b : entity work.ram_sdp
    generic map (DEPTH => SCREEN_PIXELS, WIDTH => color_t'length)
    port map (clk => clk, we => we_b, waddr => waddr, wdata => wdata,
              raddr => raddr, rdata => rdata_b);

  process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        front <= '0';
      elsif swap = '1' then
        front <= not front;
      end if;

      front_read <= front;
      rdata <= rdata_a when front_read = '0' else rdata_b;
    end if;
  end process;
end architecture;
