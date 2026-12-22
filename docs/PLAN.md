# trixel: project plan

Status: **approved on 2026-12-22**, with the Vivado work moved earlier (see section 10).
Current stage: **5**.

## 1. What we are building

A small 3D GPU in VHDL-2008 for the Digilent Nexys A7-100T. It draws a lit,
spinning 3D cube over VGA, with no processor and no vendor IP.

- **First milestone:** the cube spinning in simulation, saved as a GIF (stage 4).
- **Who it is for:** job interviews. The README leads with the GIF, the
  architecture, how it was tested and measured results.
- **Explanations:** VHDL basics are skipped; the 3D ideas are explained from zero.

**Not included:** textures, smooth shading, transparency, cutting triangles that
cross the camera plane, external DDR2 memory, and the USB model loader itself.
The model memory gets a write port now, so the loader can be added later.

## 2. How a frame is drawn

```
 model memory          geometry                       raster                      display
+-------------+   +------------------+   +---------------------------+   +--------------------+
| vertices    |-->| rotate           |   | triangle setup            |   | frame buffer A / B |
| triangles   |   | project to 2D    |-->| fill, 1 pixel per clock   |-->| scan-out, 2x scale |--> VGA
| colours     |   | store the result |   | depth test + depth buffer |   | 640x480            |
+-------------+   +------------------+   +---------------------------+   +--------------------+
```

1. Clear the hidden frame buffer and the depth buffer.
2. Rotate and project every vertex once, and store the results.
3. For each triangle: skip it if it faces away, otherwise fill it. A pixel is
   written only if it is nearer than what is already there.
4. At the next vertical blank, swap the two frame buffers. The screen never shows
   a half-drawn frame.

If a frame is not ready in time, the old one is shown again.

## 3. Main choices

| Choice | Picked | Why not the alternative |
|---|---|---|
| Filling triangles | Edge functions: test each pixel against the 3 sides | Scanline filling needs fewer pixel tests but has more special cases. Edge functions are what real GPUs use. |
| Depth value | 1/distance, larger is nearer | Plain distance does not change evenly across the screen, so it gives wrong results between vertices. |
| Clocks | One 100 MHz clock, with VGA stepping every 4th cycle | A separate 25.175 MHz clock needs a clock generator and careful crossing between clocks. |
| Number type | `signed`/`unsigned` with documented formats | `fixed_pkg` hides the rounding. We need Python to match it bit for bit. |
| Lighting | One brightness per triangle, normal stored with the model | Computing normals on the FPGA needs a square root for no visible gain. |
| Model file | `.obj` converted by Python to memory files | Any 3D tool can export `.obj`. |

## 4. Clocks and time budget

- System clock: 100 MHz, from the board. Everything runs on it.
- VGA: 800 x 525 total at 25 MHz = **59.52 Hz**. The standard asks for 59.94 Hz;
  the 0.7% difference is normally accepted by monitors.
- One screen refresh = 1,680,000 clock cycles.

| Step, for the cube | Cycles (estimate) |
|---|---|
| Clear both buffers | 76,800 |
| 8 vertices | about 400 |
| Setup of about 6 visible triangles | about 500 |
| Fill, worst angle | about 76,000 |
| **Total** | **about 154,000, or 9% of one refresh** |

So the cube should hold 60 fps with a lot of room for bigger models.

**Measured in simulation (stage 5):** between 122,000 and 156,500 clocks, depending on
the angle. Lighting is only about 100 of them.

## 5. Number formats

`Qm.n` = m bits before the point (including the sign) and n bits after it.
`UQ` = unsigned.

| Value | Format | Bits | Notes |
|---|---|---|---|
| Model x, y, z | Q2.14 | 16 | The converter scales every model to fit a radius of 1.0 |
| Sine, cosine, matrix | Q2.14 | 16 | Holds exactly 1.0 |
| Angle | 16-bit counter | 16 | Top 10 bits pick one of 1,024 sine table entries |
| Rotated x, y, z | Q4.14 | 18 | Fits one input of a DSP multiplier |
| Scale k = 300 / distance | UQ9.9 | 18 | One division per vertex, used for x, y and depth |
| Screen x, y | Q12.4 | 16 | 1/16 pixel steps, so motion looks smooth |
| Depth | top 16 bits of k | 16 | 0 = nothing drawn yet |
| Edge functions | Q28.8 | 36 | |
| Depth counter and its steps | UQ16.12 | 28 | Wrap around on purpose, see the check below |
| Triangle normal | Q1.9 | 10 each | |
| Colour | RGB 4:4:4 | 12 | |
| Brightness | UQ1.8 | 9 | 0.0 to 1.0 |

**Axes:** x right, y up, z towards the viewer. The camera is at z = 3, so
distance = 3 - z. A model of radius 1 reaches at most 106 pixels from the centre
and always fits the 240-pixel height.

**Checked with a throwaway calculation:**

- Worst screen position error: 0.044 pixel, over 600,000 random points.
- Worst depth error: 1.06 steps. For a model of radius 1, depths run from about
  9,600 to 19,200.
- Depth steps get huge for triangles seen almost edge-on. Cutting them off at 29 bits
  gave wrong depths. Now the counters wrap around instead. The result is then exact with
  only 28 bits, because the depth inside a triangle always fits.

## 6. Block RAM budget (A7-100T: 135 blocks of 36 Kb)

| Memory | Size | Blocks |
|---|---|---|
| Frame buffer A | 76,800 x 12 | 28.5 |
| Frame buffer B | 76,800 x 12 | 28.5 |
| Depth buffer | 76,800 x 16 | 37.5 |
| Model vertices | 1,024 x 48 | 1.5 |
| Model triangles | 2,048 x 72 | 4.0 |
| Projected vertices | 1,024 x 49 | 1.5 |
| Sine table | 1,024 x 16 | 0.5 |
| **Total** | | **102.0 of 135 (76%)** |

- It fits, with 33 blocks free. If Vivado splits the big buffers in the least
  efficient way, the total is 127.5, which still fits.
- **It does not fit the A7-50T**, which has 75 blocks. That board would need the
  picture drawn in 4 bands with a quarter-size depth buffer (about 74 blocks, very
  tight). Not planned.
- One triangle record is 72 bits: three 10-bit vertex numbers, a 12-bit colour and
  a 30-bit normal.
- Multipliers: about 15 of 240 DSP blocks after stage 5 (estimate until Vivado reports it).

## 7. Modules

One module per file in `rtl/`. All have `clk` and a synchronous `rst`, which are not
listed. Only the memories `ram_sdp`, `sincos` and `model_mem` have no `rst`: block RAM
contents cannot be reset, and a loaded model should survive the reset button.
Units that take several cycles use `start` in and `done` out.

**Shared**

| Module | Inputs | Outputs | Tested by |
|---|---|---|---|
| `trixel_pkg` | - | constants and types | used by every test |
| `ram_sdp` | write enable, address, data; read address | read data, 1 cycle later | first and last address, read and write to the same address, contents from a file |
| `divider` | `start`, numerator, denominator | quotient, `done` | random and extreme values against Python, dividing by zero ends |

**Display**

| Module | Inputs | Outputs | Tested by |
|---|---|---|---|
| `vga_timing` | - | `pixel_tick`, x, y, active, hsync, vsync, `frame_start` | every pulse width and period counted over 2 frames |
| `test_pattern` | `frame_start` | frame buffer writes, `swap` (same as the renderer) | images against Python, frame that takes too long |
| `framebuffer` | write port, read address, `swap` | pixel colour, 2 cycles later | writes never reach the visible buffer |
| `scanout` | VGA timing, pixel colour | read address, VGA pins | a simulated monitor rebuilds the 640x480 image from the pins |

**Raster**

| Module | Inputs | Outputs | Tested by |
|---|---|---|---|
| `line_draw` | `start`, two end points | pixel x, y, valid, `done` | all 8 directions, single point, off-screen parts, same pixels in both directions |
| `tri_setup` | `start`, 3 projected vertices | bounding box, edge values, area, skip flag, `done` | random triangles against Python, zero area, facing away |
| `depth_setup` | `start`, 3 projected vertices, area | depth at the first pixel, steps, `done` | random triangles and very steep ones against Python |
| `tri_raster` | `start`, setup values | pixel x, y, depth, valid, `done` | shared edges have no gaps and no double pixels, thin and off-screen triangles |
| `tri_draw` | `start`, 3 projected vertices, wireframe | pixel x, y, depth, valid, `done` | filled and wireframe, one triangle right after the other |
| `depth_test` | pixel x, y, depth, colour; `clear` | frame buffer writes, `clear_done`, busy | near over far, far over near, equal depth, back-to-back pixels, second frame |

**Geometry**

| Module | Inputs | Outputs | Tested by |
|---|---|---|---|
| `sincos` | angle | sine, cosine | all 1,024 angles against Python |
| `rot_matrix` | `start`, pitch, yaw | 3x3 matrix, `done` | 0, 90, 180, 270 degrees and random angles |
| `vec_rotate` | `start`, matrix, vector | rotated vector, `done` | random and largest vectors |
| `project` | `start`, rotated vector | screen x, y, depth, too-close flag, `done` | centre, screen edges, too close to the camera |
| `model_mem` | write port, vertex number, triangle number | vertex, triangle, counts | load a second model through the write port and draw it |
| `tri_fetch` | `start`, 3 vertex numbers, projected vertices | 3 corners, drawable flag, `done` | first and last vertex, a corner too close to the camera |
| `render_ctrl` | `frame_start`, counts, `loading`, every `done` | every `start`, `swap` | order of steps, empty model, frame that takes too long, no new frame while `loading`, largest model |
| `render_core` | `frame_start`, angles, mode, model write port | frame buffer writes, `swap` | full frames of two models against Python, one loaded through the write port |

**Lighting and controls**

| Module | Inputs | Outputs | Tested by |
|---|---|---|---|
| `lighting` | `start`, turned normal, colour, on/off | shaded colour, `done` | facing the light, sideways, facing away, normals that are too long, switched off |
| `debounce` | raw button | one pulse per press | bouncing input, short glitches, held during a reset |
| `anim_ctrl` | button presses, `frame_start` | pitch, yaw | each button, highest speed, pause, angle wrap-around |
| `fps_counter` | a pulse for every new picture | 2 digits | known frame rates, 0, more than 99 |
| `text_overlay` | x, y, 2 digits | text pixel on/off | every number from 0 to 99 as an image against Python |

**Board**

| Module | Inputs | Outputs | Tested by |
|---|---|---|---|
| `trixel_top` | 100 MHz clock, reset, 5 buttons, 3 switches | VGA pins | one full frame captured from the VGA pins. Starts in stage 2 with the test pattern and grows each stage. |

**Controls:** each arrow button pushes the front of the model a bit faster in its
direction, centre pauses. Switch 0 shows wireframe (this uses `line_draw`), switch 1 shows
the test pattern, switch 2 turns lighting off.

## 8. How we test

1. **Python integer renderer** (`model/`): uses the same whole-number maths as the
   VHDL. Frames must match **exactly, 0 pixels different**.
2. **Python floating-point renderer:** ordinary maths, written separately. It checks
   that the integer version is correct, so both cannot share the same mistake
   unnoticed. Small differences are allowed only at triangle edges.
3. **A testbench for every module**, including edge cases. Each one checks itself
   and fails with a clear message.
4. **Synthesis check:** GHDL's `--synth` runs on every module, to catch code that
   cannot become hardware before Vivado is installed.
5. **I look at the images myself** before calling a stage done.

| Command | Does |
|---|---|
| `python tools/test.py` | Runs all tests. Independent testbenches run in parallel. |
| `python tools/gif.py` | Renders the frames in simulation and makes the GIF |
| `python tools/fpga.py --stage N` | Runs Vivado and writes the results into section 10 |

Tools needed: GHDL 6.0.0 (`winget install ghdl.ghdl.ucrt64.mcode`). Python 3.11,
numpy and Pillow are already installed.

## 9. Risks

| Risk | What we do about it |
|---|---|
| Simulation is slow: one refresh is 1.68 million cycles | GIF frames skip the VGA timing and are drawn in parallel. Only a few tests go through the VGA pins. Speed was measured in stage 1 (section 10). |
| Vivado treats code differently from GHDL | Simple, standard RAM and register styles, plus the synthesis check. Vivado runs after every stage from stage 2 on, so differences show up early. |
| Some path is too slow for 100 MHz | Registers after every multiply and wide add. Vivado's timing report is checked after every stage, not only at the end. |
| A monitor rejects 59.52 Hz | Unlikely. The fix is a clock generator, kept separate from the rest of the design. |
| Only 16 levels per colour, so brightness changes in steps | Judge it on the stage 5 GIF. If it looks bad, I propose dithering. |
| Vivado is not installed yet when stage 2 ends | Work continues in simulation. Missed reports are caught up as soon as it is installed. |
| A loaded model comes too close to the camera | The converter scales models to fit. A triangle with a too-close vertex is skipped. |
| A model is changed while it is being drawn | A "loading" signal stops new frames from starting. |

## 10. Stages

One branch per stage. Each is pushed, then merged without squashing after approval.
Later checklists are added just before each stage starts.

| Stage | Branch | Result to show |
|---|---|---|
| 1. Simulator setup | `stage-1-sim-setup` | A frame saved from simulation |
| 2. VGA, test pattern, **Vivado project** | `stage-2-vga` | 640x480 image rebuilt from the VGA pins; a project script and `.xdc` ready for your board |
| 3. Lines and triangles | `stage-3-raster` | Wireframe and filled triangles |
| 4. Spinning cube | `stage-4-cube` | **GIF of the spinning cube** |
| 5. Lighting, FPS, buttons | `stage-5-lighting` | GIF of the lit cube with FPS |
| 6. Final board work | `stage-6-board` | Final board testing, timing fixes, board guide |

**Vivado from stage 2 on.** The project script and the `.xdc` pin file are the last
tasks of stage 2, so the VGA pattern can be tried on the real board early. Once
Vivado is installed, synthesis and implementation run after every stage, and the
results go in this table:

| Stage | Block RAM (of 135) | DSP (of 240) | LUT (of 63,400) | 100 MHz timing |
|---|---|---|---|---|
| 2 | | | | |
| 3 | | | | |
| 4 | | | | |
| 5 | | | | |
| 6 | | | | |

Stage 1 has no board design yet, so there is nothing to report for it. Until Vivado
has run, block RAM use and timing in this plan are estimates.

### Stage 1 checklist

- [x] **1.1 Project skeleton:** folders, `.gitignore`, `CLAUDE.md`, short README.
      *Done when* a file placed in `build/` does not show up in `git status`.
- [x] **1.2 Install GHDL.**
      *Done when* `ghdl --version` prints 6.0.0.
- [x] **1.3 Test runner** `tools/test.py`.
      *Done when* a passing testbench shows PASS, and a deliberately broken one
      shows FAIL and makes the command fail.
- [x] **1.4 Synthesis check** in the test runner.
      *Done when* it rejects a deliberately non-synthesizable file.
- [x] **1.5 `ram_sdp`** and its testbench.
      *Done when* all its edge cases pass.
- [x] **1.6 Saving images** from a testbench, and conversion to PNG.
      *Done when* a small known image comes back with every pixel the same.
- [x] **1.7 Image compare tool.**
      *Done when* it reports 0 for equal images and finds a single changed pixel.
- [x] **1.8 `framebuffer`** and its testbench, which draws and saves a 320x240 frame.
      *Done when* the frame matches Python exactly and I have looked at it.
- [x] **1.9 Wrap up:** README, `CLAUDE.md`, explanation, measured simulation speed.
      *Done when* the branch is pushed and you have the image.

**Measured simulation speed:** the frame buffer test needs about 1.5 s to start, then
simulates about 140,000 clocks per second. A cube frame is estimated at 154,000 clocks,
so a GIF is practical. The full pipeline will be slower than this small design.

### Stage 2 checklist

- [x] **2.1 `vga_timing`** and its testbench.
      *Done when* every pulse, gap and period of two full frames has exactly the
      length the 640x480 standard asks for.
- [x] **2.2 `test_pattern`** and its testbench: colour bars, one brightness ramp per
      colour, a border and a moving box.
      *Done when* the frames match Python exactly and an unfinished frame is never
      shown.
- [x] **2.3 Simulated monitor** in `sim/`. Like a real one, it sees only the VGA pins.
      *Done when* it rejects a picture that is shifted by one pixel.
- [x] **2.4 `scanout`** and its testbench.
      *Done when* the monitor's 640x480 picture is the stored one, exactly doubled, and
      the colour pins are black outside the picture.
- [x] **2.5 `trixel_top`** and its testbench.
      *Done when* the monitor shows the test pattern with 0 different pixels.
- [x] **2.6 Pin file** `constraints/nexys_a7_100t.xdc`.
      *Done when* a test confirms that every port has a pin and that no pin is used twice.
- [ ] **2.7 Vivado scripts:** create the project, build the bitstream and report the
      results.
      *Done when* one command does it all and fills in the table above. Without Vivado
      this stays open. **Written, but not run in Vivado yet.**
- [x] **2.8 Wrap up:** README, explanation, steps for trying it on the board.
      *Done when* the branch is pushed and you have the image.

**Measured simulation speed:** the complete design runs at about 500,000 clocks per
second, after moving address arithmetic out of the clocked processes. One frame seen
through the VGA pins takes 3 to 4 s, the full test suite about 14 s.

### Stage 3 checklist

- [x] **3.1 Python reference** `model/raster.py` for lines and filled triangles.
      *Done when* its own tests show that a mesh of triangles covers every pixel exactly
      once, and that it agrees with exact point-in-triangle maths.
- [x] **3.2 Several runs per testbench** in the test runner, each with other settings.
      *Done when* one failing run makes the test fail.
- [x] **3.3 `line_draw`** and its testbench.
      *Done when* random and special lines give the same pixels as Python.
- [x] **3.4 `tri_setup`** and its testbench.
      *Done when* every output equals Python for random, tiny, huge and flat triangles.
- [x] **3.5 `tri_raster`** and its testbench.
      *Done when* it gives exactly the pixels of the reference, each one once.
- [x] **3.6 `tri_draw`** and its testbench: one triangle, filled or as wireframe.
      *Done when* triangles can follow each other directly without disturbing each other.
- [x] **3.7 `wheel_demo`** and its testbench: a colour wheel of 12 triangles.
      *Done when* the filled and the wireframe image match Python and I looked at both.
- [x] **3.8 Top level** with switches for wireframe and test pattern.
      *Done when* the simulated monitor shows all three pictures with 0 different pixels.
- [x] **3.9 Wrap up:** README, explanation, Vivado results if it is installed by then.
      *Done when* the branch is pushed and you have the images. **Vivado is not installed yet, so its
      results for stages 2 and 3 are still missing.**

**Time per frame:** the wheel needs about 154,000 of the 1,680,000 clocks available, 9%:
76,800 to clear the buffer and 77,000 to search the bounding boxes. The full test suite
takes about 25 s.

### Stage 4 checklist

- [x] **4.1 Model files:** `assets/cube.obj`, a second model for tests, and the converter.
      *Done when* the converted cube has 8 vertices and 12 triangles, all facing outwards.
- [x] **4.2 Python reference** for whole frames, and a separate ray caster to check it.
      *Done when* both agree on every pixel that is not next to an edge.
- [x] **4.3 `divider`** and its testbench.
      *Done when* random and extreme divisions equal Python, and dividing by zero ends.
- [x] **4.4 `sincos` and `rot_matrix`** and their testbenches.
      *Done when* all 1,024 angles and many matrices equal Python.
- [x] **4.5 `vec_rotate` and `project`** and their testbenches.
      *Done when* random and extreme points equal Python, and points too close to the
      camera are reported.
- [x] **4.6 `model_mem`** and its testbench.
      *Done when* it starts with the model from a file, and another one can be written.
- [x] **4.7 Depth of every pixel:** `depth_setup`, `tri_raster`, `tri_draw`.
      *Done when* every pixel has the same depth as in Python.
- [x] **4.8 `depth_test`** and its testbench.
      *Done when* the nearer pixel wins, whichever is drawn first.
- [x] **4.9 Renderer:** `tri_fetch`, `render_ctrl`, `render_core` and their testbenches.
      *Done when* full frames of two models match Python and I looked at them.
- [x] **4.10 Top level** shows the spinning cube instead of the wheel.
      *Done when* the simulated monitor shows it with 0 different pixels.
- [x] **4.11 GIF** with `python tools/gif.py`.
      *Done when* one command makes it, it loops without a jump and I looked at it.
- [x] **4.12 Wrap up:** README, explanation, Vivado results if it is installed by then.
      *Done when* the branch is pushed and you have the GIF. **Vivado is still not installed, so its
      results for stages 2 to 4 are missing.**

**At the first Vivado run, check two things that simulation cannot show:** that the
model file is found (the setting `MODEL` in `vivado/create_project.tcl`), and that the big
memories really became block RAM.

### Stage 5 checklist

- [x] **5.1 Python reference** for lighting.
      *Done when* its brightness agrees with ordinary floating-point maths, and I looked at
      the lit cube from several sides.
- [x] **5.2 `lighting`** and its testbench.
      *Done when* random and special triangles get the same colour as in Python.
- [x] **5.3 Renderer with lighting,** which can be switched off.
      *Done when* full frames of two models match Python, lit and unlit.
- [x] **5.4 `fps_counter`** and its testbench.
      *Done when* it shows known frame rates, also 0, and stops at 99.
- [x] **5.5 `text_overlay`** and its testbench.
      *Done when* all numbers from 0 to 99 match Python and I can read them.
- [x] **5.6 `debounce`** and its testbench.
      *Done when* a bouncing button gives exactly one press and a short glitch gives none.
- [x] **5.7 `anim_ctrl`** and its testbench.
      *Done when* every button does what section 7 says.
- [x] **5.8 Top level** with buttons, switch 2 and the frame rate on the screen, and the
      new pins in the `.xdc`.
      *Done when* the simulated monitor shows the effect of every button and switch with 0
      different pixels.
- [x] **5.9 Frame rate** of the complete design.
      *Done when* one whole second was simulated and I have read the number on the simulated
      monitor. Takes minutes, so it is done once and is not part of the tests.
      **Result: 59 FPS after 100 million clocks (12 minutes of simulation).**
- [x] **5.10 GIF** of the lit cube with its frame rate.
      *Done when* `python tools/gif.py` makes it and I looked at it.
- [x] **5.11 Wrap up:** README, explanation, Vivado results if it is installed by then.
      *Done when* the branch is pushed and you have the GIF. **Vivado is still not installed, so its
      results for stages 2 to 5 are missing.**

**On the real board, check what simulation cannot show:** how long the buttons really
bounce, and whether the darkest colours can be told apart on your monitor.

## 11. Working rules

- The `trixel/` folder in the brief is the root of this repository.
- Commits are small, one change each, `type(scope): summary`, under your name only.
- Every commit builds and passes all tests.
- Generated files stay in `build/`. Only the GIF and images in `docs/` are committed.
- If the plan changes, this file is updated and the reason is explained.

## 12. Changes to this plan

| Date | Change | Why |
|---|---|---|
| 2026-12-22 | Vivado project script and `.xdc` moved from stage 6 to the end of stage 2. Vivado reports after every stage. Stage 6 is now final board testing, timing fixes and the guide. | To test on the real board early and find synthesis or timing problems while they are small. |
| 2026-12-22 | `vga_timing` makes its own pixel enable (`pixel_tick`). `test_pattern` draws into the frame buffer instead of straight to the screen. | Fewer signals. The board test in stage 2 then covers the real memory path, and in stage 4 the renderer replaces the pattern without other changes. |
| 2026-12-22 | Depth slopes and `divider` moved from stage 3 to stage 4. | They are only needed for the depth test, and can be tested together with it. |
| 2026-12-22 | New modules `tri_draw` and `wheel_demo`. | `tri_draw` hides the choice between filled and wireframe. The demo puts the triangle hardware on the board one stage earlier, so Vivado can report its size and timing. |
| 2026-12-22 | Switch 1 shows the test pattern, lighting moves to switch 2. | The pattern could not be tried on the real board yet, and stays useful for finding cable problems. |
| 2026-12-22 | Depth counters wrap around in 28 bits instead of being 36 bits wide. | Always right inside a triangle, even for the steepest ones, and smaller. |
| 2026-12-22 | New modules `depth_setup` and `tri_fetch`. `wheel_demo` is gone. | One job per module. The wheel only existed to try out the triangles before the 3D part was ready. |
| 2026-12-22 | A frame during which the model changed is never shown. | It could be a mixture of two models. |
| 2026-12-22 | Second test model `assets/star.obj`. | A cube looks right even without a depth test, because its hidden sides are skipped anyway. |
| 2026-12-22 | The frame rate has 2 digits instead of 3. | The screen shows 59.52 pictures per second, so it can never be higher. |
| 2026-12-22 | `anim_ctrl` only controls the angles. | The modes come straight from the switches. |
| 2026-12-22 | No frame rate over the test pattern, and wireframe lines are not lit. | The pattern must stay exactly as it is to find cable problems. A line has no side that light could fall on. |
| 2026-12-23 | The renderer test also draws a model that uses all 1,024 vertices. | A deliberate bug showed that only a full memory reveals normals being stored as vertices. |
