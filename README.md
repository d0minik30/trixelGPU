# trixel

A small 3D GPU written in VHDL-2008 for the Digilent Nexys A7-100T. The goal is a
lit 3D cube spinning in real time over VGA, drawn entirely by the FPGA: no
processor, no vendor IP.

![Spinning cube](docs/images/cube.gif)

*Drawn by the simulated hardware, not by Python. All 150 frames match the Python
reference on every pixel. Lighting follows in stage 5.*

At 100 MHz a cube frame takes at most 156,000 clock cycles, 9% of the time between two
screen refreshes.

## Pipeline

```mermaid
flowchart LR
  M[Model memory<br/>vertices, triangles, colours] --> R[Rotate]
  R --> P[Project<br/>3D to 2D]
  P --> F[Fill triangles]
  F --> Z[Depth test]
  Z --> B[Double frame buffer<br/>320x240, 12-bit]
  B --> V[VGA scan-out<br/>640x480]
  classDef done fill:#1a7f37,color:#fff,stroke:#1a7f37
  class M,R,P,F,Z,B,V done
```

Green parts are built and tested in simulation. Lighting is still to come.

The cube is not built into the hardware. The model comes from `assets/cube.obj` and is
stored in a memory that can be rewritten while the design runs.

## Status

| Stage | State |
|---|---|
| 1. Simulator setup, frame buffer, saving frames | done |
| 2. VGA timing, test pattern, Vivado project | done in simulation, Vivado run pending |
| 3. Lines and filled triangles | done in simulation, Vivado run pending |
| 4. Spinning cube | done in simulation, Vivado run pending |
| 5. Lighting, FPS counter, buttons | next |
| 6. Final board work | |

## Run it

Needs [GHDL](https://github.com/ghdl/ghdl) and Python 3.11 with numpy and Pillow.

```powershell
winget install ghdl.ghdl.ucrt64.mcode
```

```powershell
python tools/test.py
```

This compiles all VHDL, runs every testbench in parallel and checks that every module
can be synthesized. Saved frames land in `build/sim/<testbench>/`.

```powershell
python tools/gif.py
```

This draws the GIF above with the simulated hardware, in about a minute.

With [Vivado](https://www.amd.com/en/products/software/adaptive-socs-and-fpgas/vivado.html)
installed, `python tools/fpga.py` builds the bitstream and reports resource use and timing.
See the [board guide](docs/board-guide.md).

## How it is tested

- Every module has a self-checking testbench. The test command fails if one is missing.
- Testbenches save frames as images, and Python compares them pixel by pixel. The
  only accepted result is 0 different pixels.
- The Python reference is tested as well. A shaken mesh of 60 triangles must cover all
  76,800 pixels exactly once: no gaps, no pixel drawn twice.
- A second renderer checks the whole 3D reference. It is a ray caster with ordinary
  floating-point maths and shares no code with it.
- A second model, two pyramids pushed through each other, can only be drawn right if the
  depth test works for every pixel. The tests load it through the memory's write port.
- The top level is tested through its pins only. A simulated monitor locks onto the sync
  pulses and samples the colours by time, like a real screen.
- GHDL synthesizes every module, which catches latches, double drivers and other code
  that cannot become hardware.

## More

- [How it works](docs/how-it-works.md), explained in simple words
- [Board guide](docs/board-guide.md): build it and run it on the Nexys A7
- [Project plan](docs/PLAN.md): modules, number formats, memory budget, risks
