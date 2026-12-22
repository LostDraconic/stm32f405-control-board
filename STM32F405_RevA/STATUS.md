# Rev A verification status

[Board overview](../README.md) · [Design review](DESIGN_REVIEW.md) · [Original check log](Gate_Log.csv) · [Bring-up plan](BRINGUP.md)

**December 21, 2026 design check** · 12 passed · 3 blocked · 5 awaiting hardware

The schematic and PCB layout are complete. I’m still reviewing the manufacturing files and component choices before ordering prototypes. The results below cover the design files and calculations. There are no bench measurements yet.

## Checks and reports

The numbers match the entries in [Gate_Log.csv](Gate_Log.csv) and the filenames in [evidence](evidence/).

| Check | Status | Result and supporting files |
| --- | --- | --- |
| 01 · Project access | Passed | Altium saved and reopened the [footprint library](evidence/G01_PcbLib_readback_after_reopen.txt) and [symbol library](evidence/G01_SchLib_readback_after_reopen.txt). |
| 02 · Libraries | Passed | All 39 placed footprints matched the project library in the [footprint comparison](evidence/G03_footprint_comparison_report.html). |
| 03 · Parts | Blocked | [Pad dimensions](evidence/G01_footprint_check.txt) and [pin mapping](evidence/G02_symbol_footprint_mapping_check.txt) passed the available checks. Exact passive part numbers and the LTST-C190KGKT drawing are outstanding. |
| 04 · Power | Passed | The [calculation](evidence/G04_power_budget.txt) estimates 107 mA on board and a 43 °C regulator junction rise at 5.5 V input, before connecting peripherals. The combined J3 and J4 budget is 100 mA. |
| 05 · Clock | Passed | The [clock calculation](DESIGN_REVIEW.md#clock-and-bus-timing) gives 0.58 mA/V against a 1 mA/V limit. C5, C6 and R10 still need bench checks. |
| 06 · Schematic | Passed | The [electrical rule check](evidence/G06_compile_violations.csv) reported zero errors and one warning. R5 holds BOOT0 low without an active driver. |
| 07 · Netlist | Passed | The [exported netlist](evidence/G07_STM32F405_RevA_Protel.NET) matched [118 connected pins across 24 nets](evidence/G07_check_connectivity_result.txt). The design leaves 40 pins open intentionally. |
| 08 · PCB transfer | Passed | [PCB pad assignments](evidence/G08_check_connectivity_pcb_pads.txt) matched the intended connections after transferring 39 components and 24 nets. |
| 09 · Mechanical layout | Passed | [Outline and holes](evidence/G15_cam_sanity_check.txt) match the 78 × 52 mm design with four 3.2 mm mounting holes. Fabricator rules still need review. |
| 10 · Placement | Blocked | The [placement export](automation/placed_readback.txt) matches the layout plan. Vendor models are missing, so the 3D clearance check is pending. |
| 11 · Routing | Passed | The [layout checker](evidence/G11_layout_checker_result.txt) reported zero errors. Its [self-test](evidence/G11_layout_checker_selftest.txt) caught a short, an open and an off-angle trace. |
| 12 · PCB rules | Passed | The [Altium DRC report](evidence/G12_DRC_report.txt) shows zero violations and zero warnings, including the unrouted net check. |
| 13 · Saved design | Passed | After reopening the project, [DRC](evidence/G13_DRC_after_save_close_reopen.txt) and [connectivity](evidence/G13_check_connectivity_after_reopen.txt) still passed. All [164 track segments and 49 vias](evidence/G13_copper_vs_model.txt) matched the model. |
| 14 · Manufacturing package | Blocked | Altium generated the outputs. Twelve of 26 [BOM entries](evidence/G14_STM32F405_RevA_BOM.csv) still have `SELECT` in the part number field. |
| 15 · CAM files | Passed | A [Python check](evidence/G15_cam_sanity_check.txt) confirmed the outline, layer polarity, mask openings, holes and slots. Visual Gerber review is pending. |
| 16–20 · Bench tests | Not run | [First power, rails, reset and SWD, clocks and interfaces](BRINGUP.md) require an assembled board. |

## Before fabrication

The [remaining work](DESIGN_REVIEW.md#before-ordering) includes completing the BOM, verifying the LED footprint, adding vendor models, reviewing input protection and confirming the manufacturer’s rules. The [readings template](bench/Rail_Readings.csv) is ready for first power-up.

## Design files and outputs

I used Altium Designer Professional 26.12.2, build 26.12.2.9, with local component libraries. The [Altium project](STM32F405_RevA.PrjPcb) and the [automation project](automation/RevA_Automation.PrjScr) are separate.

- [Schematic](Project%20Outputs%20for%20STM32F405_RevA/Schematic%20Prints.PDF) · [Fabrication drawing](Project%20Outputs%20for%20STM32F405_RevA/Fabrication.pdf) · [Assembly drawing](Project%20Outputs%20for%20STM32F405_RevA/AssemblyDrawing.pdf)
- [Gerbers](Project%20Outputs%20for%20STM32F405_RevA/Gerber/) · [NC drill](Project%20Outputs%20for%20STM32F405_RevA/NC%20Drill/) · [BOM](Project%20Outputs%20for%20STM32F405_RevA/BOM/STM32F405_RevA_BOM.csv) · [Pick and place](Project%20Outputs%20for%20STM32F405_RevA/Pick%20Place/)
- [STEP model](Project%20Outputs%20for%20STM32F405_RevA/ExportSTEP/) · [IPC-2581](Project%20Outputs%20for%20STM32F405_RevA/IPC-2581%20Files/) · [ASCII export](Project%20Outputs%20for%20STM32F405_RevA/ASCII/) · [Reports](Project%20Outputs%20for%20STM32F405_RevA/Reports/)

The manufacturing outputs are drafts. The assembly and fabrication PDFs were regenerated with the selection cleared so the 5 V label displays normally.

## Component references

These are the drawings and datasheets I used for the review. The repository excludes vendor datasheets, local Altium history, the ECO log and scratch libraries.

| Part | Document | Key values used |
|---|---|---|
| U1 | ST DS8626 Rev 12 (Mar 2026) | Fig. 12 pinout agrees with the 64-pin design map. Table 92 LQFP64 D=E=12.00 BSC, D1=E1=10.00, e=0.50, b=0.17–0.27, L=0.45–0.75. Table 16 CEXT 2.2 uF ESR < 2 ohm. Table 32 Gm(startup) >= 5 mA/V, Gmcritmax 1 mA/V. RPU(NRST) 30/40/50 kohm. Rev 12 has no LQFP64 land example -> IPC-7351B nominal derived from Table 92. |
| U2 | Diodes DS39724 Rev 2-2 | SOT25: 1 VIN, 2 GND, 3 EN, 4 NC, 5 VOUT. Pad layout X 0.55, Y 0.80, C1 2.40, C2 0.95, Z 3.20 (+0.2 Z allowed by note). 3.3 V: dropout 125/200 mV @300 mA, 250/400 mV @600 mA. IQ 55/80 uA. theta-JA SOT25 184 C/W. Vin abs max 6.5 V. TSD 160 C. foldback short-circuit 50 mA. VIH(EN) >= 1.5 V. Cin/Cout 1 uF X5R/X7R min. |
| J1 | GCT USB4125 drawing Rev A6 (20/11/25) | Pads B12 B9 A5 B5 A9 A12 at X -2.75/-1.52/-0.50/+0.50/+1.52/+2.75, widths 0.80/0.76/0.70/0.70/0.76/0.80, length 1.20. 4 plated slots 0.60x1.20 in 1.10x1.70 pads at X +/-4.32, 2.60 and 6.40 from front face. pad row centre 6.48 from front face. Suffix GF gold flash, A tape&reel, 0190 = 1.90 mm stake. 3 A VBUS (collective), 48 V. |
| Y1 | Abracon ABM3B Rev U (8/27/2024) | Land 1.80x1.20 pads at X +/-2.00, Y +/-1.20. Top view: 1 lower-left, 2 lower-right, 3 upper-right, 4 upper-left. crystal 1-3, GND 2/4. 8–9.999 MHz ESR max 200 ohm, C0 max 7 pF, drive 10 typ / 100 max uW. "-10-1-U-T": CL 10 pF, +/-10 ppm tol, +/-10 ppm stab, standard temp -10..+60 C (no temp letter), T&R. |
| SW1 | Omron B3U datasheet | B3U-1000P: 2 terminals, pads 0.8x1.7 at +/-1.7 (4.2 outer / 2.6 inner), body 3.0x2.5x1.6. rating 1–50 mA, 3–12 VDC. OF 1.59 N. No terminal numbers on part. |
| D1, D2 | Lite-On LTST-C190 family (KSKT Rev K / KYKT Rev G mirrors. exact KGKT drawing pending) | 1.6x0.8x0.8. pads 0.8x0.8, 2.3 mm outer span. cathode = notched/stepped terminal on bottom view. VF 1.8–2.4 V @20 mA (family). KGKT exact sheet still to confirm. |
| J2–J4 | Würth WR-PHD 61300511121 / 61300411121 drawings | 2.54 mm pitch, 0.64 mm square pin, recommended hole 1.1 mm. |

## Altium automation notes

The [scripts](automation/) use local Windows paths. Published paths use `Owner` for the username. Update constants such as `BASE` and `LOGF` before running them in another workspace.

### Libraries and compilation

- Adding primitives with `Fp.AddPCBObject` worked when the footprint was inactive and coordinates were relative to its origin. Making the footprint current first caused Altium to drop primitives on save. `Lib.RemoveComponent` matches by name, so footprint names must be unique.
- Editing pad paste-mask fields through the scripting interface crashed ScriptingSystem.DLL. A PCB rule now suppresses paste on the test points.
- The compiler kept 25 stale duplicate components after a scripted rebuild. [Reopening the project before compiling](automation/fresh_compile.sh) cleared the stale state.
- Moving schematic objects without change notifications left the compiler out of sync. `BuildSch` applies the sheet offset during placement. The [pin test](automation/TestSch.pas) places the electrical connection one pin length from the origin in the pin’s orientation.

### Placement and connectivity

- Setting the track’s `.Net` field alone produced 128 false shorts. The script also registers each track and via with its net using `Net.AddPCBObject(Prim)` and `PCBM_BoardRegisteration`.
- After `LayerStack_V7.InsertLayer` added L2 and L3, Altium recognized the plane connections only after reopening the board. Accessing `Board.MasterLayerStack` directly caused Altium to exit.
- Manual designator placement persisted with `C.NameAutoPosition := eAutoPos_Manual` and `C.Name.MoveToXY`. Direct changes to X/YLocation reverted after modification.
- The engineering change order dialog requires interaction in Altium. The scripts pair `PCBServer.PreProcess` with `PostProcess` in a `try/finally` block so an interruption does not block saving.

### Output jobs and script execution

- The [original Gerber template](evidence/G15_Fabrication.OutJob.as_shipped.txt) omitted both internal planes. Adding layer IDs 16842753 and 16842754 restored GP1 and GP2.
- Individual via tenting flags did not persist. The `SolderMask_Vias_Tented` rule uses a −0.30 mm expansion for `IsVia`, with the default rule scoped to `not IsVia`. The mask export confirmed the result.
- DelphiScript units in this project use CRLF. LF-only files caused a declaration error, and `ASM` is reserved.
- A runtime error can leave Altium’s debugger paused. The [stop script](automation/stop.sh) ends the paused session. Launching the project with `Start-Process X2.EXE <PrjPcb>` reopened it when `WorkspaceManager:OpenObject` did not.
- The PDF output job prompts before overwriting an existing export.
