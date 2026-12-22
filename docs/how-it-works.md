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

## Stage 4: the spinning cube

### What a 3D model is

A model is two lists. The first one has the **vertices**, the corner points, each with x, y
and z. The second one has the **triangles**, each with the numbers of its three vertices
and a colour. The cube has 8 vertices and 12 triangles, two for each side.

Neighbouring triangles share their vertices. So each point has to be calculated only once
per frame, and two triangles that share a side always get exactly the same corners.

The lists come from an ordinary `.obj` file, which any 3D program can write. They are in
block RAM with a write port. Drawing another object means writing other lists, the hardware
stays the same.

### Turning the model

Every frame starts again from the original points and turns them a little further than the
time before. Turning a point works with nine numbers, the **rotation matrix**:

```
new x = m00 * x + m01 * y + m02 * z
new y = m10 * x + m11 * y + m12 * z
new z = m20 * x + m21 * y + m22 * z
```

The nine numbers come from the sine and cosine of two angles: `yaw` turns sideways, `pitch`
tilts up and down. They are the same for all points of a frame, so `rot_matrix.vhd`
calculates them once, and `vec_rotate.vhd` uses them for every point.

Sine and cosine come from a table with 1,024 entries. The cosine is the sine a quarter turn
later, so both come out of the same table.

### Making far things small

Things look smaller the farther away they are. Twice the distance, half the size. So
`project.vhd` divides by the distance:

```
scale    = 300 / distance
screen x = 160 + x * scale
screen y = 120 - y * scale
```

160 and 120 are the middle of the screen, and 300 is the zoom. The minus is there because y
points up in the 3D world, but screen rows are counted downwards.

A division is expensive in hardware. `divider.vhd` does it like you do on paper, one digit
per clock. It takes 33 clocks, and only one is needed per vertex, because x and y are then
multiplied by the same `scale`.

### Which thing is in front

Several triangles can cover the same pixel. The **depth buffer** remembers for every pixel
how near the nearest thing drawn there so far is. A new pixel is written only if it is
nearer. So the triangles can be drawn in any order.

A cube does not even need this, because its hidden sides all face away and are skipped.
These two pyramids do. They are pushed through each other, so there is no order in which
the triangles could be drawn correctly one after the other:

![Two pyramids pushed through each other](images/stage4-depth.png)

The depth that is stored is not the distance, but `scale`, which is 1/distance. The reason:
between the three corners the depth has to be filled in. On the screen, 1/distance grows
evenly from pixel to pixel, so one addition per pixel is enough. The distance itself does
not. A long floor shows why: the far half of it fits into a few rows of pixels.

### Counters that wrap around on purpose

For a triangle seen almost from the side, the depth changes by huge amounts from one pixel
to the next. The first plan was to cut off steps that are too big. A test showed that this
gives wrong depths.

The solution costs nothing: let the 28-bit counters overflow. Think of a car's odometer
with six digits. Driving 1,000,010 km moves it by exactly as much as driving 10 km. In the
same way, a sum of many steps ends at the right number even if it wraps around on the way,
as long as the right number itself fits. Inside the triangle it always does.

### The order of things

`render_ctrl.vhd` runs through the same steps for every frame:

1. Show the finished frame, then clear the other buffer and the depth buffer.
2. Turn and project all vertices, and store the results.
3. For each triangle: get its three corners, prepare it, fill it.
4. Wait until the last pixel is written.

For the cube this takes at most 156,000 clocks. There are 1,680,000 between two screen
refreshes, so 9% is used. About half of it is clearing the buffers.

### How we know it is right

- The Python reference is compared with a **ray caster**. That one works the other way
  round: for every pixel it follows the line of sight and looks which triangle it hits first.
  Both agree on every pixel that is not directly at an edge.
- The VHDL must then give the same frames as the reference, with 0 different pixels.
- The renderer starts with the cube, and the test loads the pyramids through the write port.
- The GIF is made by the simulated hardware, and each of its 150 frames is checked.

### Questions you might get

**Why fixed-point numbers and no floating point?** They are plain integers with an imaginary
point, so an addition is just an adder. The range of all values is known: the model has a
radius of 1.0 and the distance is between 2 and 4.

**What happens to a point behind the camera?** Its distance would be zero or negative, and
the division would give nonsense. Points nearer than 1.0 are marked, and triangles with such
a corner are skipped. A bigger GPU would cut the triangle at that border instead.

**Why is the vertex work done in turn and not in a pipeline?** One vertex takes about 45
clocks. For the 8 of the cube that is nothing, and even 1,024 vertices would take 3% of a
refresh. It saves multipliers. With many more vertices, a pipeline would be the first
improvement.

**What limits the size of a model?** The memory: 1,024 vertices and 2,048 triangles. And the
time: preparing a visible triangle takes about 130 clocks, plus one per pixel of its box.

**What would you do about the time for clearing?** Clear several pixels per clock with a
wider memory, or remember per screen tile that it is empty.

## Stage 5: light, frame rate and buttons

### Why light makes it look 3D

Without light, every side of the cube has the same flat colour from everywhere. Our eyes
tell shapes apart by brightness: the side facing a lamp is bright, the one facing away is
dark. So each triangle gets one brightness, depending on how it is turned.

### The normal

To know how a triangle is turned, one arrow is enough: the **normal**. It stands straight
up from the surface, like a nail on a board. The converter calculates it once and stores it
with the triangle.

When the model turns, its normals turn too. They need exactly the same calculation as the
vertices. The unit for that, `vec_rotate.vhd`, has nothing to do while triangles are being
drawn, so it is simply used a second time. That costs 10 clocks per triangle and saves three
multipliers.

### How bright

A second arrow points towards the light. Compare the two arrows:

- both point the same way: the light hits the triangle directly, full brightness
- at a right angle: the light only grazes it, nothing
- opposite: the triangle is in the shade, nothing

The **dot product** gives exactly this number: `n.x * l.x + n.y * l.y + n.z * l.z`. Think of
a torch: held straight against a wall it makes a small bright spot. Tilt it, and the same
light spreads over a larger area, so each point gets less.

```
brightness = 96 + dot product     96 of 256 is always there, at most 256
colour     = colour * brightness / 256
```

The fixed part is called **ambient light**. In a real room the shade is not black either,
because walls and ceiling reflect light. The first try was 64 of 256, but dark blue could
hardly be told from the background.

### The frame rate

`fps_counter.vhd` counts how many finished frames were shown in one second. It counts in
decimal, one digit for tens and one for ones, so no division is needed to show the number.

On the board it should change between 59 and 60. That is not a mistake: the screen shows 59.52
pictures per second, and only whole pictures can be counted.

![One second after power-up](images/stage5-screen.png)

*Picture 61 of the complete design, rebuilt from the VGA pins by the simulated monitor.*

### Text without a frame buffer

The text is not drawn into the frame buffer. While the picture is sent to the monitor,
`text_overlay.vhd` looks at the position of every pixel and says whether it belongs to a
letter. If it does, white is sent instead of the stored colour.

The letters are a small table with 8 x 8 bits each. The position on the screen already says
everything: dropping the lowest three bits of x gives the letter, and these three bits give
the column inside it.

### Why buttons need cleaning

The contacts of a button **bounce**. For some milliseconds they open and close many times.
At 100 MHz one press would look like hundreds. `debounce.vhd` waits until the button has not
moved for 10 ms. That is too short for a person to notice.

A button also does not know our clock. If it changes at the very moment a register stores
it, the register can hang between 0 and 1 for a short time. So the signal passes two
registers first, and the second one gives it a clock to settle.

### Spinning independently of the frame rate

`anim_ctrl.vhd` turns the angles once per screen refresh, not once per finished frame. If a
large model took two refreshes per frame, it would spin just as fast, only less smoothly.

### How we know it is right

- The brightness is compared with ordinary floating-point maths, for 5,000 random triangles.
- The testbench for the button bounces it at random times that do not fit the clock.
- The top level is tested through its pins: it presses every arrow a different number of
  times, so that two swapped wires cannot cancel each other out.
- One whole second of the complete design was simulated at its real settings, 100 million
  clocks. The simulated monitor then shows "59 FPS", and every pixel is right.

### Questions you might get

**Why one brightness per triangle?** It is called flat shading and is right for a cube, whose
sides are flat. For round models, a GPU calculates the brightness for every pixel. That needs
a normal for every vertex and several more multipliers that work on every pixel.

**Does the light have a position?** No, only a direction, like the sun. Then every point of a
triangle is hit at the same angle, and one calculation per triangle is enough.

**Why are normals not affected by perspective?** The angle between surface and light does not
depend on where the camera is. So lighting is done before projecting.

**Can the cube throw a shadow?** No. Each triangle is looked at alone and does not know what
stands between it and the light. That would need a second depth buffer, seen from the light.
