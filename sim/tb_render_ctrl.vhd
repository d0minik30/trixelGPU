-- The units around the control are replaced by simple stand-ins that only wait a while.
-- Every start signal is written to a list, which has to be in the right order.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.trixel_pkg.all;
use work.tb_pkg.all;

entity tb_render_ctrl is
end entity;

architecture sim of tb_render_ctrl is
  signal clk         : std_logic := '0';
  signal rst         : std_logic := '1';
  signal frame_start : std_logic := '0';
  signal loading     : std_logic := '0';
  signal vertex_count   : vertex_count_t := (others => '0');
  signal triangle_count : triangle_count_t := (others => '0');
  signal swap, begin_frame, vertex_start, fetch_start, draw_start : std_logic;
  signal clear_done, vertex_done, fetch_done, draw_done : std_logic := '0';
  signal vertex_index   : vertex_index_t;
  signal triangle_index : triangle_index_t;
  signal drawable, pixels_busy : std_logic := '0';

  -- What has happened since the last look, for example "begin v0 v1 f0 d0 "
  type log_t is protected
    procedure add(text : string);
    impure function read_and_clear return string;
  end protected;
  type log_t is protected body
    variable content : string(1 to 40_000);
    variable length  : natural := 0;
    procedure add(text : string) is
    begin
      content(length + 1 to length + text'length + 1) := text & " ";
      length := length + text'length + 1;
    end procedure;
    impure function read_and_clear return string is
      constant RESULT : string := content(1 to length);
    begin
      length := 0;
      return RESULT;
    end function;
  end protected body;
  shared variable log : log_t;
begin
  clk <= not clk after CLK_PERIOD / 2;

  dut : entity work.render_ctrl
    port map (clk => clk, rst => rst, frame_start => frame_start, loading => loading,
              vertex_count => vertex_count, triangle_count => triangle_count, swap => swap,
              begin_frame => begin_frame, clear_done => clear_done, vertex_index => vertex_index,
              vertex_start => vertex_start, vertex_done => vertex_done,
              triangle_index => triangle_index, fetch_start => fetch_start,
              fetch_done => fetch_done, drawable => drawable, draw_start => draw_start,
              draw_done => draw_done, pixels_busy => pixels_busy);

  -- Triangle 1 is always too close to the camera.
  drawable <= '0' when triangle_index = 1 else '1';

  stand_ins : process (clk)
    variable clear_time, vertex_time, fetch_time, draw_time, busy_time : natural := 0;
    variable last_vertex   : vertex_index_t;
    variable last_triangle : triangle_index_t;

    procedure step(variable time_left : inout natural; signal done : out std_logic) is
    begin
      done <= '0';
      if time_left > 0 then
        time_left := time_left - 1;
        if time_left = 0 then
          done <= '1';
        end if;
      end if;
    end procedure;
  begin
    if rising_edge(clk) then
      check((or std_logic_vector'(begin_frame & vertex_start & fetch_start & draw_start)) = '0'
            or (clear_time + vertex_time + fetch_time + draw_time = 0), "started while another unit runs");
      step(clear_time, clear_done);
      step(vertex_time, vertex_done);
      step(fetch_time, fetch_done);
      step(draw_time, draw_done);
      if busy_time > 0 then
        busy_time := busy_time - 1;
      end if;

      if swap = '1' then
        log.add("swap");
        check(pixels_busy = '0', "swapped while pixels are still being written");
      end if;
      if begin_frame = '1' then
        log.add("begin");
        clear_time := 20;
      end if;
      if vertex_start = '1' then
        log.add("v" & integer'image(to_integer(vertex_index)));
        check(vertex_index = last_vertex, "the memory had no time to read the vertex");
        vertex_time := 5;
      end if;
      if fetch_start = '1' then
        log.add("f" & integer'image(to_integer(triangle_index)));
        check(triangle_index = last_triangle, "the memory had no time to read the triangle");
        fetch_time := 3;
      end if;
      if draw_start = '1' then
        log.add("d" & integer'image(to_integer(triangle_index)));
        draw_time := 7;
        busy_time := 12;
      end if;
      pixels_busy <= '1' when busy_time > 0 else '0';
      last_vertex   := vertex_index;
      last_triangle := triangle_index;
    end if;
  end process;

  stimulus : process
    procedure clocks(count : positive) is
    begin
      for i in 1 to count loop
        wait until rising_edge(clk);
      end loop;
      wait for 1 ns;
    end procedure;

    procedure new_picture is
    begin
      frame_start <= '1';
      clocks(1);
      frame_start <= '0';
    end procedure;

    procedure expect(events : string) is
      constant GOT : string := log.read_and_clear;
    begin
      check(GOT = events, "got '" & GOT & "', expected '" & events & "'");
    end procedure;

    -- For long lists: the first text is somewhere in it, the second one at its end.
    procedure check_last(middle, ending : string) is
      constant GOT : string := log.read_and_clear;
      variable found : boolean := false;
    begin
      for i in GOT'low to GOT'high - middle'length + 1 loop
        found := found or GOT(i to i + middle'length - 1) = middle;
      end loop;
      check(found, "'" & middle & "' is missing");
      check(GOT(GOT'high - ending'length + 1 to GOT'high) = ending, "the list ends with '"
            & GOT(GOT'high - ending'length + 1 to GOT'high) & "'");
    end procedure;
  begin
    clocks(3);
    rst <= '0';
    vertex_count   <= to_unsigned(3, vertex_count'length);
    triangle_count <= to_unsigned(3, triangle_count'length);
    clocks(50);
    expect("");

    new_picture;
    -- Changing the counts now must not matter for this frame.
    vertex_count   <= to_unsigned(1, vertex_count'length);
    triangle_count <= to_unsigned(1, triangle_count'length);
    clocks(30);
    new_picture;  -- the frame is not finished yet
    clocks(300);
    expect("begin v0 v1 v2 f0 d0 f1 f2 d2 ");

    new_picture;
    clocks(300);
    expect("swap begin v0 f0 d0 ");

    -- An empty model gives an empty frame.
    vertex_count   <= to_unsigned(0, vertex_count'length);
    triangle_count <= to_unsigned(0, triangle_count'length);
    new_picture;
    clocks(300);
    expect("swap begin ");

    -- While loading, the finished frame is still shown, but no new one starts.
    vertex_count   <= to_unsigned(1, vertex_count'length);
    triangle_count <= to_unsigned(1, triangle_count'length);
    loading <= '1';
    new_picture;
    clocks(300);
    new_picture;
    clocks(300);
    expect("swap ");
    loading <= '0';
    new_picture;
    clocks(300);
    expect("begin v0 f0 d0 ");

    -- Loading that starts in the middle of a frame: this frame is never shown.
    new_picture;
    clocks(22);
    loading <= '1';
    clocks(3);
    loading <= '0';
    clocks(300);
    expect("swap begin v0 f0 d0 ");
    new_picture;
    clocks(300);
    expect("begin v0 f0 d0 ");

    -- After a reset nothing is finished.
    rst <= '1';
    clocks(1);
    rst <= '0';
    new_picture;
    clocks(300);
    expect("begin v0 f0 d0 ");

    -- Asked in every clock, it still waits for the last pixels (checked in stand_ins).
    frame_start <= '1';
    clocks(300);
    frame_start <= '0';
    clocks(300);
    check_last("d0 swap begin v0", "v0 f0 d0 ");

    -- The largest model
    vertex_count   <= to_unsigned(MAX_VERTICES, vertex_count'length);
    triangle_count <= to_unsigned(MAX_TRIANGLES, triangle_count'length);
    new_picture;
    clocks(50_000);
    new_picture;
    clocks(1);
    check_last("v1023 f0 d0 f1 f2 d2 ", "f2047 d2047 swap begin ");
    finish_test;
  end process;
end architecture;
