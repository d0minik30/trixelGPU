# How trixel works

Simple explanations, one section per stage. VHDL knowledge is assumed, 3D graphics
knowledge is not.

## Stage 1: storing a picture and checking it

### What a frame is

A frame is a grid of 320 x 240 = 76,800 pixels. Each pixel is 12 bits: 4 each for red,
green and blue. In memory it is one long list, row by row from the top left. So pixel
(x, y) is at address `y * 320 + x`.

### Why there are two frame buffers

Drawing a frame takes time, and the screen is read out all the time. With a single
buffer you would see triangles appear one by one, and the background flash between
frames.

So there are two buffers. The screen shows one while the GPU draws into the other.
When the new picture is finished, they change roles. Nothing is copied: one bit
(`front` in `framebuffer.vhd`) says which buffer is visible, and `swap` flips it.

The cost is memory: two buffers instead of one, about 57 of the 135 block RAMs.

### Why the colour arrives two clocks late

Block RAM needs one clock to deliver its data. A second register follows after choosing
between buffer A and B. Without it, the slow block RAM output, the wiring across many
RAM blocks and the choice would all have to fit into one 10 ns clock. Whatever reads
the buffer must allow for these two clocks. This is called pipeline latency.

### How we know it is right

1. A testbench draws a known picture and saves what the "screen" side reads.
2. Python builds the same picture on its own.
3. The two are compared pixel by pixel. One wrong pixel fails the test.

The picture is chosen to reveal mistakes. The border shows if it is shifted or cut
off. The box near the top left shows if it is mirrored.

The testbench also writes the next picture while it reads the current one, one pixel
ahead of the read. If a write ever reached the visible buffer, it would be seen at once.
This was confirmed by breaking the module on purpose and watching the test fail.

### Questions you might get

**Why not swap in the middle of the screen?** You would see the top of the old picture
and the bottom of the new one. This is called tearing. From stage 2 on, the swap happens
only while the screen is between two frames.

**Why block RAM and not the board's DDR2 memory?** Block RAM answers in one clock, every
time, and needs no controller. DDR2 is much larger but has varying delays and in practice
needs a vendor IP core.

**What happens if you read and write the same address in the same clock?** The RAM gives
the old value. The testbench checks this, because the depth buffer will depend on it.

## Stage 2: getting the picture onto a screen

### How VGA works

VGA has no addresses and no "here is pixel 5". The board sends one colour after the
other, line by line, and the monitor must know when a new line and a new picture begin.
Two extra wires tell it: a short pulse on **hsync** for every line, and one on **vsync**
for every picture.

Around the visible picture there are gaps in which nothing is shown. Old tube screens
needed them to move the beam back. So a line is 800 pixels long, of which 640 are
visible, and a picture has 525 lines, of which 480 are visible. `vga_timing.vhd` is just
two counters, 0 to 799 and 0 to 524, and everything else follows from them.

### One clock instead of two

VGA needs 25 million pixels per second, the board clock runs at 100 MHz. Instead of
making a second clock, everything runs at 100 MHz and the VGA part takes a step only in
every fourth clock (`pixel_tick`). With one clock there is no signal that crosses from
one clock to another, which is a classic source of rare and hard-to-find errors.

The price is 59.52 instead of 59.94 pictures per second. Monitors normally accept that.

### Showing a small picture on a big screen

The stored picture is 320x240, the screen 640x480. So each stored pixel covers a 2x2
square. In hardware this costs nothing: drop the lowest bit of x and y.

### Keeping the colour and the sync together

Fetching a colour from the frame buffer takes time: one clock for the address, two for
the frame buffer, one for the output register. That is four clocks, exactly one pixel. So
every colour comes out one pixel late. The sync signals are held back by one pixel as
well, and nobody notices.

### When the buffers are swapped

At `frame_start`, the moment after the last visible line. The screen shows nothing then,
so the change cannot be seen. If the next picture is not finished yet, there is no swap
and the old one stays for another round.

### How we know it is right

The testbench contains a **simulated monitor**. It does what a real one does: it waits for
the sync pulses and then samples the colour wires every 40 ns. It knows nothing about the
design. The picture it receives is compared with Python, and all 307,200 pixels match.
A colour that is just one pixel late makes the test fail.

### Questions you might get

**Why a clock enable and not a divided clock?** A clock made from logic uses ordinary wires,
arrives at different times in different places, and creates a second clock domain. An
enable keeps every register on the same clean clock.

**Why must the colour be black in the gaps?** Monitors measure their black level there.
Colour in the gap makes the whole picture too dark or tinted.

**What does the test pattern prove on the real board?** The bars show swapped colour wires,
the ramps show a broken bit within a colour, the border shows a shifted picture, and the
moving box shows that both buffers and the swap work. The pattern goes through the same
frame buffer that the 3D renderer will use.
