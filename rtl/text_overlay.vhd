-- Writes the frame rate into the top left corner of the screen: "60 FPS".
--
-- The text is not in the frame buffer. While the picture is sent to the monitor, this
-- module says for every pixel whether it belongs to the text. So the text costs the
-- renderer no time, and it needs no memory except a small table with the letters.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.trixel_pkg.all;

entity text_overlay is
  port (
    clk     : in  std_logic;
    x       : in  pixel_x_t;
    y       : in  pixel_y_t;
    tens    : in  digit_t;
    ones    : in  digit_t;
    text_on : out std_logic  -- for the x and y of one clock before
  );
end entity;

architecture rtl of text_overlay is
  -- Every character has 8 x 8 pixels, '1' is on. The first ten are the digits.
  type glyph_t is array (0 to 7) of std_logic_vector(0 to 7);
  type font_t is array (0 to 15) of glyph_t;
  constant LETTER_F : natural := 10;
  constant LETTER_P : natural := 11;
  constant LETTER_S : natural := 12;
  constant SPACE    : natural := 13;
  constant FONT : font_t := (
    0        => ("01111000", "11001100", "11001100", "11001100",
                 "11001100", "11001100", "01111000", "00000000"),
    1        => ("00110000", "01110000", "00110000", "00110000",
                 "00110000", "00110000", "01111000", "00000000"),
    2        => ("01111000", "11001100", "00001100", "00011000",
                 "00110000", "01100000", "11111100", "00000000"),
    3        => ("01111000", "11001100", "00001100", "00111000",
                 "00001100", "11001100", "01111000", "00000000"),
    4        => ("00011000", "00111000", "01111000", "11011000",
                 "11111100", "00011000", "00011000", "00000000"),
    5        => ("11111100", "11000000", "11111000", "00001100",
                 "00001100", "11001100", "01111000", "00000000"),
    6        => ("01111000", "11000000", "11000000", "11111000",
                 "11001100", "11001100", "01111000", "00000000"),
    7        => ("11111100", "00001100", "00011000", "00110000",
                 "00110000", "00110000", "00110000", "00000000"),
    8        => ("01111000", "11001100", "11001100", "01111000",
                 "11001100", "11001100", "01111000", "00000000"),
    9        => ("01111000", "11001100", "11001100", "01111100",
                 "00001100", "00001100", "01111000", "00000000"),
    LETTER_F => ("11111100", "11000000", "11000000", "11111000",
                 "11000000", "11000000", "11000000", "00000000"),
    LETTER_P => ("11111000", "11001100", "11001100", "11111000",
                 "11000000", "11000000", "11000000", "00000000"),
    LETTER_S => ("01111000", "11001100", "11000000", "01111000",
                 "00001100", "11001100", "01111000", "00000000"),
    others   => (others => "00000000"));

  -- The screen is divided into fields of 8 x 8 pixels. The text is in row 1, from
  -- column 1 to 6.
  signal column : unsigned(5 downto 0);
  signal glyph  : natural range 0 to 15;
begin
  column <= x(8 downto 3);

  with to_integer(column) select glyph <=
    to_integer(tens) when 1,
    to_integer(ones) when 2,
    LETTER_F         when 4,
    LETTER_P         when 5,
    LETTER_S         when 6,
    SPACE            when others;

  process (clk)
  begin
    if rising_edge(clk) then
      text_on <= FONT(glyph)(to_integer(y(2 downto 0)))(to_integer(x(2 downto 0)));
      if y(7 downto 3) /= 1 or (column = 1 and tens = 0) then  -- "5 FPS", not "05 FPS"
        text_on <= '0';
      end if;
    end if;
  end process;
end architecture;
