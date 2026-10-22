# BEETLE FPGA template

FPGA design for the Arty S7-50. `ArtyS7Top.sv` is the shared board top level
that hosts both the Lighthouse and Crypto modules.

---

## On the ESAT servers

Vivado is not on the `PATH` by default.

```bash
source ~micasusr/design/scripts/xilinx_vitis_2025.1.rc
vivado &
```

The `.rc` only sets environment variables, so it has to be sourced again in
every shell (or put in a startup script).

## Opening it the first time

**Do not use File > New Project.** There is no project file to open yet. A
script builds the project from the sources in this folder, and you run that
script once.

1. Open **Vivado**: the Start Menu on Windows, or `vivado &` from a terminal
   once the environment is sourced as above.
2. On the welcome screen, find the **Tcl Console** at the bottom of the window.
3. Type this one line, replacing the placeholder with wherever you put this
   folder:

   ```tcl
   source {<path to>/fpga-template/scripts/create_project.tcl}
   ```
4. Press Enter. The project is created and opens by itself.

Keep the **curly braces** `{ }` around the path. Tcl does no substitution
inside braces, so the path is taken literally whatever it contains, including
spaces and backslashes.

## Opening it again afterwards

After that first run the project exists, so from then on just open it normally:

```text
vivado/BeetleFPGA.xpr
```

either by double-clicking it or through **File > Open Project**.

---

## Re-running the script

Run `source ...create_project.tcl` again whenever you want to:

- start from a clean project, for instance after something breaks
- pick up files that someone else added
- move to a different Vivado version

It deletes `vivado/` and rebuilds it. That is safe and expected, because your
work is in `rtl/`, `sim/` and `constraints/`, never in `vivado/`.

Editing `LighthouseTOP.sv` in the Vivado editor writes straight to
`rtl/lighthouse/LighthouseTOP.sv`, and reconfiguring the clocking IP writes
back to `ip/clk_wiz_48M/clk_wiz_48M.xci`. Edit in Vivado or in a text editor,
it makes no difference, it is the same file.

**What does not survive a rebuild** is anything that lives in the project
rather than in a file:

| Change                                                                    | Survives?                                                 |
| ------------------------------------------------------------------------- | --------------------------------------------------------- |
| Editing any`.sv`, `.vh` or `.xdc`                                   | yes, it is the real file                                  |
| Reconfiguring IP in the GUI                                               | yes, written back to the`.xci`                          |
| A new file saved into`rtl/`, `sim/` or `constraints/`               | yes, picked up on the next run                            |
| **Add Sources without selecting proper destination (rtl/sim)**                     | **no, it lands in `vivado/`**                     |
| **New IP from the IP catalog**                                      | **no, unless you also put the `.xci` in `ip/`** |
| **Changing the top module, run strategy or sim runtime in the GUI** | **no, it is project settings**                      |

**IMPORTANT!!!!**
So when you add a file, save it into the right folder under `rtl/` or `sim/`
first, then re-run the script (do NOT leave the default project flder but select where you want it saved so either LH or CRYPTO or SIM). If you add IP, copy its `.xci` into `ip/`. And
if you change a project setting you want to keep, put it in
`scripts/create_project.tcl` so it is applied every time.

## Running a simulation

The simulation top is `sim/lighthouse/ExampleTB.sv`. Click **Run Simulation >
Run Behavioral Simulation**. The run length is already set to 100 us; the
Vivado default of 1 us is too short to see anything here.

To run a different testbench, right-click it in the Sources panel and choose
**Set as Top**.

## Building a bitstream

**Generate Bitstream** produces both a `.bit` and a `.bin` in
`vivado/BeetleFPGA.runs/impl_1/`. The `.bit` is what you program over JTAG, the
`.bin` is what goes into the QSPI flash for standalone boot.

---

## What is in here

```text
rtl/
  common/       ArtyS7Top.sv, the board top level, plus shared helpers
  lighthouse/   the given Lighthouse modules
  crypto/       Crypto design, empty
sim/
  lighthouse/   ExampleTB.sv
  crypto/       empty
constraints/    ArtyS7.xdc, pin assignments, timing and bitstream settings
ip/             clk_wiz_48M, only the .xci is kept
host/           main_template.cpp, the Pico side that parses the UART frames
scripts/        create_project.tcl
vivado/         the generated project, disposable
```

New files are found automatically, so adding sources means putting them in the
right folder and re-running the script. No editing of the script needed.

## Where your code goes

`rtl/common/ArtyS7Top.sv` already provides the 100 MHz to 48 MHz clocking, the
reset, the four sensors brought up and kept in watch mode, the LEDs and all the
UART pins.

Inside it, **both module instantiations are commented out**, one for
`LighthouseTOP` and one for the Crypto block with its UART wiring sketched.
Uncomment the one you are working on and connect it. Until then its UART output
is undriven and synthesis will warn about it, which is normal for an untouched
template.

- **Lighthouse** goes in `rtl/lighthouse/LighthouseTOP.sv`, currently a skeleton
  holding the shared timestamp counter and a commented example of the
  four-sensor generate block.
- **Crypto** goes in `rtl/crypto/`. The top level expects `clk` and `reset`, a
  UART pair in from SWIPT and a UART pair out to the host.

## Given Lighthouse modules

| File                                           | Role                                                   |
| ---------------------------------------------- | ------------------------------------------------------ |
| `Sampler.sv`                                 | DDR sampling of the D line, 16 samples per symbol      |
| `EnvelopeSync.sv`                            | two-flop synchroniser on the E line, with edge pulses  |
| `TS4231Configurator.sv`, `SensorConfig.sv` | bring the TS4231 sensors into watch mode at power-up   |
| `LFSR_engine.sv`                             | one LFSR step for a selected polynomial                |
| `Polynomials.vh`                             | the 32 tap masks                                       |
| `LEDPulseStretcher.sv`                       | stretches short events so they are visible on the LEDs |

`Polynomials.vh` is a header included inside a module, not compiled on its own.
Its folder is already on the include path of both the design and the simulation
fileset.