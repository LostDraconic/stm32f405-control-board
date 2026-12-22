# STM32F405 Embedded Control Board

**Niketh Nallamolu** · Electrical Engineering, Rensselaer Polytechnic Institute · 2026

A four-layer STM32F405 board for testing SPI and I²C peripherals while the SWD debugger stays connected. A USB-C input supplies 5 V to an AP2112K regulator, which powers the microcontroller at 3.3 V.

Rev A is a native Altium Designer project, and all of it is in [`STM32F405_RevA/`](STM32F405_RevA). I wrote the brief: the parts kit, the pin map, the outline and connector positions, the design rules and twenty acceptance gates. Claude Code, an AI agent, built the project against that brief through Altium's scripting interface: libraries, schematic, placement, routing and outputs. The evidence for each gate is in the project folder. The board has not been fabricated or measured.

![Rev A in Altium Designer, all layers: USB-C and the regulator on the left, the STM32F405 in the centre, SWD, SPI and I²C headers down the right edge and test points TP1 to TP4 along the bottom](assets/rev-a-pcb.webp)

*Rev A in the Altium PCB editor, all layers. Top copper is red and bottom copper blue. The mirrored text is bottom silkscreen, seen through the board.*

[Rev A project](STM32F405_RevA) · [Status and gates](STM32F405_RevA/STATUS.md) · [Design review](STM32F405_RevA/DESIGN_REVIEW.md) · [Bring-up plan](STM32F405_RevA/BRINGUP.md) · [Python voltage checker](check_rails.py) · [Case study](https://nikethnallamolu.com/projects/stm32-control-board/)

## Rev A at a glance

| | |
| --- | --- |
| Board | 78 × 52 mm, four layers: top signals, L2 ground plane, L3 3.3 V plane, bottom signals. Four 3.2 mm mounting holes. |
| Parts | 39 placed: STM32F405RGT6, AP2112K-3.3 regulator, 8 MHz crystal, USB-C receptacle for 5 V power, SWD, SPI1 and I²C1 headers, power and status LEDs, a reset button and four test points. |
| Checks | Altium DRC: 0 violations and 0 warnings after save, close and reopen. 24 nets and 118 connected pins match the expected netlist. 164 of 164 tracks and 49 of 49 vias read back as designed. |
| Power | 107 mA worst case on the board and a 43 °C regulator junction rise at 5.5 V in. That sets a 100 mA budget for the 3V3 pins on J3 and J4 together. Calculated, not measured. |
| Gates | 12 of 20 pass. Three are blocked on exact order codes for the passives, one LED drawing and vendor 3D models. The last five need a real board. See [`Gate_Log.csv`](STM32F405_RevA/Gate_Log.csv). |

![Altium 3D view of the top of the board, with pads and silkscreen but no component bodies](assets/rev-a-3d.webp)

*3D view from the assembly output job. Pads and silkscreen only, until the footprints get vendor 3D models.*

## What's in the project folder

| Path | Contents |
| --- | --- |
| [`STM32F405_RevA.PrjPcb`](STM32F405_RevA/STM32F405_RevA.PrjPcb) | The Altium project. Open this one. |
| `STM32F405_RevA.SchDoc`, `STM32F405_RevA.PcbDoc` | The schematic (one A3 sheet) and the four-layer board. |
| `STM32F405_RevA.SchLib`, `STM32F405_RevA.PcbLib` | Project-local symbol and footprint libraries, built from the manufacturers' drawings. |
| `STM32F405_RevA_Fabrication.OutJob`, `STM32F405_RevA_Assembly.OutJob` | The output jobs. |
| [`Project Outputs for STM32F405_RevA/`](STM32F405_RevA/Project%20Outputs%20for%20STM32F405_RevA) | What the output jobs wrote: Gerbers with both planes, NC drill, IPC-2581, BOM, pick-and-place, STEP, an ASCII board export, the DRC and footprint-comparison reports, and the schematic, fabrication and assembly PDFs. |
| [`evidence/`](STM32F405_RevA/evidence) | The files behind each gate, named by gate number (G01 to G15). |
| [`automation/`](STM32F405_RevA/automation) | The DelphiScript and Python that built and checked the project, with their logs. `layout.py` is the placement and routing model, with a clearance and connectivity checker and its self-test. `power_budget.py` is the Gate 04 calculation. |
| [`STATUS.md`](STM32F405_RevA/STATUS.md), [`Gate_Log.csv`](STM32F405_RevA/Gate_Log.csv) | Where each gate stands and its evidence. |
| [`DESIGN_REVIEW.md`](STM32F405_RevA/DESIGN_REVIEW.md) | Layout review notes, including the NRST track that ran under the crystal in the first layout and was moved. |
| [`BRINGUP.md`](STM32F405_RevA/BRINGUP.md) | The bench plan for gates 16 to 20, with tables to fill in. Nothing in it has been measured. |
| [`bench/Rail_Readings.csv`](STM32F405_RevA/bench/Rail_Readings.csv) | An empty readings sheet in the format `check_rails.py` reads. |

### Open it

- **In Altium Designer:** open `STM32F405_RevA/STM32F405_RevA.PrjPcb`. It was built in Altium Designer 26.12. The libraries are project-local, so nothing else is needed.
- **Without Altium:** the PDFs in `Project Outputs for STM32F405_RevA/` show the schematic and the fabrication and assembly drawings. The Gerbers open in any Gerber viewer and the STEP file in any MCAD tool.

### Not released for fabrication

The outputs are drafts. Before ordering: pick exact order codes for the 12 BOM lines still marked SELECT, decide on ESD and fuse protection for the USB input, and check the Gerbers against the chosen fab's rules.

### About these files

- The scripts hard-code the project folder in constants such as `BASE` and `LOGF` near the top. Point them at your own copy before running anything.
- Before publishing, the Windows user name in local paths was replaced with `Owner`, in the scripts, logs, reports and native Altium files. Nothing else in the project folder was changed.
- Left out: Altium's local history, the ECO log, scratch libraries from library testing, and the manufacturers' datasheets. The datasheets used were ST DS8626 (STM32F405), Diodes DS39724 (AP2112), Abracon ABM3B, the GCT USB4125 drawing, Würth 61300411121 and 61300511121, Omron B3U and Lite-On LTST-C190.

## Design choices

![USB-C input, 3.3 V regulator, STM32F405, debug and peripheral headers, and test points](assets/architecture.svg)

| Task | Design choice | Why it matters |
| --- | --- | --- |
| Trace a power fault | TP1 (5 V) and TP2 (3.3 V) share a ground reference at TP3 | Comparing both readings helps isolate a low input voltage from a regulator or load problem. |
| Check the MCU supply | Decoupling capacitors close to the MCU supply pins, each with its own via into the ground plane | Short connections between the supply pins, capacitors and ground help reduce loop inductance. |
| Debug with peripherals attached | Separate SWD, SPI and I²C headers and a reset test point (TP4) | The debugger can stay connected while a peripheral is under test. |

## First-prototype validation plan

I wrote a Python script to compare each measured rail voltage with its nominal value and flag readings outside the specified tolerance. For the first prototype, I plan to measure both rails under the same load, then use an oscilloscope to check for brief supply dips during startup. The [bench procedure](docs/bring-up.md) covers power, reset, SWD and peripheral checks, and the [Rev A bring-up plan](STM32F405_RevA/BRINGUP.md) adds expected values and tables for each step.

### Try the voltage check

This standalone recreation of the comparison tool uses the Python standard library. Run from the repository root with Python 3.9 or newer.

```sh
python -m unittest -v
python check_rails.py examples/synthetic.csv
```

The **synthetic example** deliberately puts the second rail outside its example tolerance.

```text
PASS  TP1_5V      5.02 V  (+0.02 V)
FAIL  TP2_3V3     3.17 V  (-0.13 V)
```

The second reading is 130 mV below nominal, beyond the example limit of 100 mV. The command returns `1` for this case, `0` when every reading passes and `2` for invalid input. Replace the [CSV](examples/synthetic.csv) with your own readings and absolute tolerances in volts. The example values are illustrative and do not establish board performance.
