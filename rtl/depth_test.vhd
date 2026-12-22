-- Decides for every pixel whether it is visible, and writes the frame.
--
-- The depth buffer remembers for each pixel how near the nearest thing drawn there so
-- far is. A new pixel is written only if it is nearer. So triangles may be drawn in
-- any order, and may even pass through each other.
--
-- 'clear' fills the frame with the background and the depth buffer with 0 (nothing).
--
-- A pixel takes four clocks from here to the depth buffer, and a new one can start in
-- every clock:    address -> read depth -> register -> compare and write
-- The same pixel may therefore come again after four clocks at the earliest. Within a
-- triangle none comes twice, and between two triangles there is a longer pause. (Lines
-- of a wireframe meet in the corners, but there the depth and colour are the same.)
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.trixel_pkg.all;

entity depth_test is
  port (
    clk        : in  std_logic;
    rst        : in  std_logic;
    clear      : in  std_logic;  -- only while not busy
    clear_done : out std_logic;  -- one clock
    valid      : in  std_logic;  -- not while clearing
    x          : in  pixel_x_t;
    y          : in  pixel_y_t;
    depth      : in  depth_t;    -- larger is nearer
    color      : in  color_t;
    busy       : out std_logic;  -- pixels are still on their way
    -- To the frame buffer
    we         : out std_logic;
    waddr      : out pixel_addr_t;
    wdata      : out color_t
  );
end entity;

architecture rtl of depth_test is
  type pixel_t is record
    addr  : pixel_addr_t;
    depth : depth_t;
    color : color_t;
  end record;
  type pipeline_t is array (1 to 3) of pixel_t;
  signal stage       : pipeline_t;
  signal stage_valid : std_logic_vector(1 to 3) := "000";

  signal clearing : std_logic := '0';
  signal address  : pixel_addr_t;
  signal nearer   : std_logic;

  signal write       : std_logic := '0';
  signal write_addr  : pixel_addr_t := (others => '0');
  signal write_depth : depth_t := (others => '0');
  signal read_depth  : std_logic_vector(15 downto 0);
  signal old_depth   : depth_t;
begin
  address <= pixel_address(x, y);
  nearer  <= '1' when stage(3).depth > old_depth else '0';
  busy    <= write or (or stage_valid);  -- 'or' of all three bits

  depth_buffer : entity work.ram_sdp
    generic map (DEPTH => SCREEN_PIXELS, WIDTH => 16)
    port map (clk => clk, we => write, waddr => write_addr,
              wdata => std_logic_vector(write_depth),
              raddr => stage(1).addr, rdata => read_depth);

  process (clk)
  begin
    if rising_edge(clk) then
      clear_done  <= '0';
      write       <= '0';
      stage_valid <= valid & stage_valid(1 to 2);

      if valid = '1' then
        stage(1) <= (addr => address, depth => depth, color => color);
      end if;
      if stage_valid(1) = '1' then
        stage(2) <= stage(1);
      end if;
      if stage_valid(2) = '1' then
        stage(3)  <= stage(2);
        old_depth <= unsigned(read_depth);
      end if;

      if clearing = '1' then
        if write_addr = SCREEN_PIXELS - 1 then
          clearing   <= '0';
          clear_done <= '1';
        else
          write      <= '1';
          write_addr <= write_addr + 1;
        end if;
      elsif clear = '1' then
        clearing    <= '1';
        write       <= '1';
        write_addr  <= (others => '0');
        write_depth <= (others => '0');
        wdata       <= BACKGROUND;
      elsif stage_valid(3) = '1' then
        write       <= nearer;
        write_addr  <= stage(3).addr;
        write_depth <= stage(3).depth;
        wdata       <= stage(3).color;
      end if;

      if rst = '1' then
        clearing    <= '0';
        clear_done  <= '0';
        write       <= '0';
        stage_valid <= "000";
      end if;
    end if;
  end process;

  we    <= write;
  waddr <= write_addr;
end architecture;
