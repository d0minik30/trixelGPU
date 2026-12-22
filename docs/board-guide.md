# Running trixel on the Nexys A7-100T

Not tried on a real board yet. The steps will be corrected after the first test.

## You need

- Nexys A7-100T with its micro-USB cable
- a VGA monitor and cable (an HDMI-only monitor needs an *active* VGA-to-HDMI adapter)
- Vivado, free tier, with Artix-7 devices and the cable drivers selected in the installer

## Steps

1. Connect the USB cable to the port labelled **PROG UART**, connect the monitor, and
   switch the board on.
2. Build the bitstream:

   ```powershell
   python tools/fpga.py --stage 5
   ```

   It ends with the block RAM, DSP and LUT use, and with whether 100 MHz is reached.
   It also writes them into the table in `docs/PLAN.md`.
3. Load it into the board:

   ```powershell
   python tools/fpga.py program
   ```

   The design stays until the board is switched off.

To look around in Vivado itself, run `python tools/fpga.py project` and open
`build/vivado/trixel.xpr`.

## What you should see

| Switch | Picture |
|---|---|
| all down | the spinning cube with light |
| 0 up | the spinning cube as wireframe |
| 1 up | the test pattern |
| 2 up | the spinning cube without light |

| Button | Effect |
|---|---|
| up, down, left, right | pushes the front of the cube in that direction. Each press makes it faster, and against the spin slower |
| centre | pause, and go on |
| CPU RESET (red) | everything starts again |

![Spinning cube](images/cube.gif)

At the start, the cube turns sideways once in 4.3 seconds. The top left corner shows 0 FPS for
one second, then it changes between 59 and 60.

If the cube looks wrong, look at the test pattern first. It shows whether the cable, the
colours and the timing are right.

![Test pattern](images/stage2-vga.png)

In the test pattern, a small box moves to the right, one pixel per frame, and needs about
5 seconds to cross the screen.

| What you see | Likely cause |
|---|---|
| "No signal" or "out of range" | The monitor does not accept 59.52 Hz, or the design was not loaded |
| Bars in the wrong colour order | Two colour channels are swapped |
| A ramp with steps out of order, or doubled steps | One wire within that colour is wrong |
| Border missing on one side | Use the monitor's "auto adjust" first. If it stays, the timing is off |
| Box torn in two while moving | The buffers are swapped at the wrong time |
| Box does not move | The buffers are not swapped |
| Pattern is right, but there is only dark blue instead of the cube | The model memory is empty. Search Vivado's synthesis messages for `cube_vertices.mem` |
| One press counts several times, or none | The button bounces longer than 10 ms. Make `BUTTON_STABLE` in `trixel_top.vhd` larger |
| The number is below 59 | A frame takes longer than one refresh. This cannot happen with the cube |
