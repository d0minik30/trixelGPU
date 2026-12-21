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
