# trixel

A small 3D GPU written in VHDL-2008 for the Digilent Nexys A7-100T. The goal is a
lit 3D cube spinning in real time over VGA, drawn entirely by the FPGA: no
processor, no vendor IP.

![A frame saved from the simulated frame buffer](docs/images/stage1-frame.png)

*Stage 1: a 320x240 test frame, written into the double frame buffer in simulation,
read back and saved as an image.*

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
  class B done
```

Green parts are built and tested. The others are planned.

## Status

| Stage | State |
|---|---|
| 1. Simulator setup, frame buffer, saving frames | done |
| 2. VGA timing, test pattern, Vivado project | next |
| 3. Lines and filled triangles | |
| 4. Spinning cube | |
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

## How it is tested

- Every module has a self-checking testbench. The test command fails if one is missing.
- Testbenches save frames as images, and Python compares them pixel by pixel. The
  only accepted result is 0 different pixels.
- GHDL synthesizes every module, which catches latches, double drivers and other code
  that cannot become hardware.

## More

- [How it works](docs/how-it-works.md), explained in simple words
- [Project plan](docs/PLAN.md): modules, number formats, memory budget, risks
