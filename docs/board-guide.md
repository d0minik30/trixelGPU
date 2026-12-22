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
   python tools/fpga.py --stage 4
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
| all down | the spinning cube |
| 0 up | the spinning cube as wireframe |
| 1 up | the test pattern |

![Spinning cube](images/cube.gif)

The cube turns sideways once in 4.3 seconds. The red CPU RESET button puts it back to
its first position.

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
