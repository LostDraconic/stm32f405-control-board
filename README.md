# STM32F405 Embedded Control Board

**Niketh Nallamolu** · Electrical Engineering, Rensselaer Polytechnic Institute · 2026

I designed this STM32F405 board to test SPI and I²C sensors with the SWD debugger connected. If a sensor stops responding, I want to pause the firmware and probe the power rails without disturbing the wiring.

**Rev A** · PCB layout complete · 0 DRC violations and 0 warnings · Fabrication and bench testing pending

[Schematic PDF](STM32F405_RevA/Project%20Outputs%20for%20STM32F405_RevA/Schematic%20Prints.PDF) · [Altium project](STM32F405_RevA/) · [Design review](STM32F405_RevA/DESIGN_REVIEW.md) · [Test plan](STM32F405_RevA/BRINGUP.md) · [Interactive case study](https://nikethnallamolu.com/projects/stm32-control-board/)

![Altium layout of the 78 × 52 mm PCB. USB-C and the regulator sit on the left, the STM32F405 is in the center, the three headers are on the right and the test points run along the bottom.](assets/rev-a-pcb.webp)

*Rev A in Altium Designer. Red traces are on the top layer and blue traces are on the bottom.*

## What I designed

I mapped the pins, set the routing rules and laid out the power, clock and interface circuits in Altium Designer. I used Python and DelphiScript to automate parts of schematic capture, placement and routing, with occasional help from Claude Code. I also wrote a [Python voltage checker](check_rails.py) for bring-up.

| Board | Rev A |
| --- | --- |
| Microcontroller | STM32F405RGT6, LQFP-64, 8 MHz external crystal |
| Power | 5 V from USB-C, regulated to 3.3 V by an AP2112K |
| Layout | 78 × 52 mm, 39 components, dedicated ground and 3.3 V planes |
| Interfaces | SWD with reset, SPI1 on PA4–PA7, I²C1 on PB6 and PB7 |

## Three design decisions

**Keeping the reset trace clear of the crystal.** During layout review, I found that the bottom-layer reset trace ran under the edge of the 8 MHz crystal. I shifted that segment 1.8 mm, then checked the route again in the saved PCB file. You can follow [NRST in the layout data](STM32F405_RevA/evidence/G13_copper_readback_after_reopen.csv).

**Probing both sides of the regulator.** I put TP1 on the 5 V input and TP2 on the 3.3 V output, with a shared ground at TP3. If the output dips, I can check whether the input dipped at the same time. TP4 lets me probe reset while the debugger stays attached.

**Setting a current budget for sensors.** I estimated a worst-case board load of 107 mA. At 5.5 V input and 40 °C ambient, the [regulator thermal model](STM32F405_RevA/evidence/G04_power_budget.txt) left 103 mA for peripherals. I rounded that down to **100 mA shared across J3 and J4**. I’ll check the estimate on the first prototype.

![USB-C feeds the AP2112K regulator. The 3.3 V rail powers the STM32F405, with separate SWD, SPI and I²C headers and four test points.](assets/architecture.svg)

## What I verified in Altium

| Check | Result |
| --- | --- |
| [Schematic electrical rules](STM32F405_RevA/evidence/G06_compile_violations.csv) | 0 errors and 1 reviewed warning. BOOT0 has no active driver because R5 pulls it low. |
| [Pin connections](STM32F405_RevA/evidence/G13_check_connectivity_after_reopen.txt) | All 118 connected pins matched the pin map across 24 nets. I left 40 pins unconnected by design. |
| [PCB design rules](STM32F405_RevA/evidence/G13_DRC_after_save_close_reopen.txt) | 0 violations and 0 warnings after reopening the project, including the check for unrouted nets. |
| [Routing comparison](STM32F405_RevA/evidence/G13_copper_vs_model.txt) | All 164 track segments and 49 vias in the saved board matched the Python model. |

The [verification log](STM32F405_RevA/STATUS.md) covers 20 checks. Twelve passed. Three are pending part numbers, an LED drawing or component models. The final five require an assembled board.

## Before the first prototype

The [manufacturing files](STM32F405_RevA/Project%20Outputs%20for%20STM32F405_RevA/) are **drafts**. I still need to finalize 12 [bill of materials](STM32F405_RevA/evidence/G14_STM32F405_RevA_BOM.csv) entries, confirm component clearances, review USB-C input protection and check the Gerbers against the fabricator’s rules.

Once I have a board, I’ll check both rails under the same load and look for startup dips with an oscilloscope. Then I’ll verify reset, SWD and the clock before running an SPI loopback and reading a known I²C device ID. The [bench guide](docs/bring-up.md) has the header pinouts and test points.

<details>
<summary>View the PCB in Altium’s 3D viewer</summary>

![Rev A board outline, pads and silkscreen in Altium’s 3D viewer. Component bodies are absent.](assets/rev-a-3d.webp)

This view shows the pads and silkscreen. The mechanical clearance check still needs the component models.

</details>

## Try the voltage checker

Run these commands from the repository root with Python 3.9 or newer. The checker uses the standard library.

```sh
python -m unittest -v
python check_rails.py examples/synthetic.csv
```

The [synthetic example](examples/synthetic.csv) includes one deliberately low reading to demonstrate how the script flags a fault.

```text
PASS  TP1_5V      5.02 V  (+0.02 V)
FAIL  TP2_3V3     3.17 V  (-0.13 V)
```

The second reading is 130 mV below nominal, outside the example tolerance of 100 mV. The script returns `0` when all readings pass, `1` for an out-of-range reading and `2` for an input error. For bench data, fill in a copy of the [readings template](STM32F405_RevA/bench/Rail_Readings.csv).

## Open the design

- **Altium Designer** — Open [STM32F405_RevA.PrjPcb](STM32F405_RevA/STM32F405_RevA.PrjPcb) with the project folder intact. I used Altium Designer 26.12 with project-local libraries.
- **PDFs** — Review the [schematic](STM32F405_RevA/Project%20Outputs%20for%20STM32F405_RevA/Schematic%20Prints.PDF), [fabrication drawing](STM32F405_RevA/Project%20Outputs%20for%20STM32F405_RevA/Fabrication.pdf) and [assembly drawing](STM32F405_RevA/Project%20Outputs%20for%20STM32F405_RevA/AssemblyDrawing.pdf).
- **Automation** — [Layout model](STM32F405_RevA/automation/layout.py) · [Power calculation](STM32F405_RevA/automation/power_budget.py) · [Altium scripts](STM32F405_RevA/automation/) · [Verification reports](STM32F405_RevA/evidence/). Some automation scripts use local Windows paths. Update those paths for your workspace before running them.
