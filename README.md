# trixel

A small 3D GPU written in VHDL-2008 for the Digilent Nexys A7-100T. The goal is a
lit 3D cube spinning in real time over VGA, drawn entirely by the FPGA: no
processor, no vendor IP.

![Colour wheel, filled and as wireframe](docs/images/stage3-triangles.png)

*Stage 3: twelve triangles, filled and as wireframe. A simulated monitor rebuilt both
640x480 pictures from the VGA pins alone. Every pixel matches the Python reference.*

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
  class F,B,V done
```

Green parts are built and tested. The others are planned.

## Status

| Stage | State |
|---|---|
| 1. Simulator setup, frame buffer, saving frames | done |
| 2. VGA timing, test pattern, Vivado project | done in simulation, Vivado run pending |
| 3. Lines and filled triangles | done in simulation, Vivado run pending |
| 4. Spinning cube | next |
| 5. Lighting, FPS counter, buttons | |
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

With [Vivado](https://www.amd.com/en/products/software/adaptive-socs-and-fpgas/vivado.html)
installed, `python tools/fpga.py` builds the bitstream and reports resource use and timing.
See the [board guide](docs/board-guide.md).

## How it is tested

- Every module has a self-checking testbench. The test command fails if one is missing.
- Testbenches save frames as images, and Python compares them pixel by pixel. The
  only accepted result is 0 different pixels.
- The Python reference is tested as well. A shaken mesh of 60 triangles must cover all
  76,800 pixels exactly once: no gaps, no pixel drawn twice.
- The top level is tested through its pins only. A simulated monitor locks onto the sync
  pulses and samples the colours by time, like a real screen.
- GHDL synthesizes every module, which catches latches, double drivers and other code
  that cannot become hardware.

## More

- [How it works](docs/how-it-works.md), explained in simple words
- [Board guide](docs/board-guide.md): build it and run it on the Nexys A7
- [Project plan](docs/PLAN.md): modules, number formats, memory budget, risks
