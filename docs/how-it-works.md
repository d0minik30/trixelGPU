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

## Stage 3: lines and filled triangles

### Why triangles

Every 3D model on a graphics card is made of triangles. Three points always lie in one
plane, so a triangle can never be bent, and any other shape can be cut into triangles.
If the hardware can fill one triangle fast, it can draw everything.

### How a triangle is filled

The question for every pixel is: inside or outside? The trick is to look at the three
sides one at a time.

Each side is a line that cuts the screen into two halves. A small formula, the **edge
function**, gives a number for every pixel: positive on one side of the line, negative on
the other, zero exactly on it. A pixel is inside the triangle if it is on the inner side
of **all three** lines.

```
value = dy * (px - ax) - dx * (py - ay)      (ax, ay) = start of the side
                                             (dx, dy) = its direction
```

What makes this good for hardware: when you move one pixel to the right, the value always
changes by the same amount (`dy`), and one pixel down always by another (`-dx`). So the
multiplications are needed only once per triangle, in `tri_setup.vhd`. After that,
`tri_raster.vhd` needs just three additions per pixel and looks at three sign bits. It
finishes one pixel in every clock.

### The bounding box

Testing the whole screen for a tiny triangle would be a waste. `tri_setup` finds the
smallest rectangle around the triangle, cuts it off at the screen border, and only that
rectangle is searched.

### Neighbours: no gaps, no double pixels

Two triangles that share a side must fit together perfectly. What about a pixel whose
centre lies exactly on the shared side? If both draw it, it is drawn twice. If neither
does, there is a hole.

The rule is: such a pixel belongs to a triangle only if the side is a **left or a top
side** of it. A side that is on the left of one triangle is on the right of its neighbour,
so exactly one of them draws the pixel. In hardware this costs a single "minus 1".

### Which way a triangle faces

The corners are listed counter-clockwise, as seen from the front. Seen from behind, the
same corners run clockwise, and the area comes out negative. Such a triangle is on the
back of the object and is skipped. For a cube this saves half of the work.

The area is free: the three edge values always add up to twice the area of the triangle,
whichever pixel you take.

### Positions finer than a pixel

Corners are stored in 1/16 pixels. If they were rounded to whole pixels, a slowly turning
cube would visibly shake.

### Lines

`line_draw.vhd` uses Bresenham's method from 1962. It walks along the line one pixel at a
time and keeps track of how far it is off the true line. Once it is off by more than half
a pixel, it takes a step sideways. No multiplication, no division.

### How we know it is right

- The Python reference is checked first: a mesh of 60 triangles with shaken corners must
  cover each of the 76,800 pixels exactly once, and it must agree with exact geometry.
- The VHDL must then give the same pixels as the reference, for hundreds of random and
  awkward triangles: tiny, huge, flat, off-screen, facing away.
- The colour wheel is a hard case, because twelve triangles meet in one point.

### Questions you might get

**Why not fill line by line (scanline)?** It tests fewer pixels, but it must cut each
triangle into an upper and a lower part and follow two sides with divisions. Edge functions
treat all triangles alike, and several pixels can be tested at the same time. That is why
real GPUs use them.

**What is wasted?** About half of a bounding box lies outside the triangle. That costs time
but no correctness, and there is time to spare.

**How would you make it faster?** Test 2x2 pixels at once: four times the adders, about four
times the speed. Or leave a row as soon as the triangle has ended.

**Why 36 bits for the edge values?** Corners may lie up to 2,048 pixels off the screen in
1/16 steps. Differences need 17 bits, their products 34 and the subtraction 35, so 36
leaves one bit to spare.
