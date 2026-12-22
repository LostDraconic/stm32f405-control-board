# STM32F405 Control Board Rev A — STATUS

Last update: 2026-12-21 23:30 (session 1)

## Environment
- Altium Designer Professional 26.12.2 (build 26.12.2.9), `C:\Program Files\Altium\AD26\X2.EXE`, local mode ("Not Connected" to any workspace). No cloud publishing used.
- Automation: DelphiScript run from the command line against the running instance
  (`X2.EXE -RScriptingSystem:RunScript(ProjectName=...\automation\RevA_Automation.PrjScr|ProcName=<unit>.pas><proc>)`).
  Verified: probe script wrote `automation\probe_out.txt` (20:23).
- Project folder: `C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA` (new; kit files untouched).

## Primary references read (copies in `reference\datasheets`)
| Part | Document | Key values used |
|---|---|---|
| U1 | ST DS8626 Rev 12 (Mar 2026) | Fig. 12 pinout matches U1_Pin_Map.csv all 64 rows; Table 92 LQFP64 D=E=12.00 BSC, D1=E1=10.00, e=0.50, b=0.17–0.27, L=0.45–0.75; Table 16 CEXT 2.2 uF ESR < 2 ohm; Table 32 Gm(startup) >= 5 mA/V, Gmcritmax 1 mA/V; RPU(NRST) 30/40/50 kohm. Rev 12 has no LQFP64 land example -> IPC-7351B nominal derived from Table 92. |
| U2 | Diodes DS39724 Rev 2-2 | SOT25: 1 VIN, 2 GND, 3 EN, 4 NC, 5 VOUT. Pad layout X 0.55, Y 0.80, C1 2.40, C2 0.95, Z 3.20 (+0.2 Z allowed by note). 3.3 V: dropout 125/200 mV @300 mA, 250/400 mV @600 mA; IQ 55/80 uA; theta-JA SOT25 184 C/W; Vin abs max 6.5 V; TSD 160 C; foldback short-circuit 50 mA; VIH(EN) >= 1.5 V; Cin/Cout 1 uF X5R/X7R min. |
| J1 | GCT USB4125 drawing Rev A6 (20/11/25) | Pads B12 B9 A5 B5 A9 A12 at X -2.75/-1.52/-0.50/+0.50/+1.52/+2.75, widths 0.80/0.76/0.70/0.70/0.76/0.80, length 1.20; 4 plated slots 0.60x1.20 in 1.10x1.70 pads at X +/-4.32, 2.60 and 6.40 from front face; pad row centre 6.48 from front face. Suffix GF gold flash, A tape&reel, 0190 = 1.90 mm stake. 3 A VBUS (collective), 48 V. |
| Y1 | Abracon ABM3B Rev U (8/27/2024) | Land 1.80x1.20 pads at X +/-2.00, Y +/-1.20. Top view: 1 lower-left, 2 lower-right, 3 upper-right, 4 upper-left; crystal 1-3, GND 2/4. 8–9.999 MHz ESR max 200 ohm, C0 max 7 pF, drive 10 typ / 100 max uW. "-10-1-U-T": CL 10 pF, +/-10 ppm tol, +/-10 ppm stab, standard temp -10..+60 C (no temp letter), T&R. |
| SW1 | Omron B3U datasheet | B3U-1000P: 2 terminals, pads 0.8x1.7 at +/-1.7 (4.2 outer / 2.6 inner), body 3.0x2.5x1.6; rating 1–50 mA, 3–12 VDC; OF 1.59 N. No terminal numbers on part. |
| D1, D2 | Lite-On LTST-C190 family (KSKT Rev K / KYKT Rev G mirrors; official KGKT PDF blocked) | 1.6x0.8x0.8; pads 0.8x0.8, 2.3 mm outer span; cathode = notched/stepped terminal on bottom view. VF 1.8–2.4 V @20 mA (family). KGKT exact sheet still to confirm. |
| J2–J4 | Würth WR-PHD 61300511121 / 61300411121 drawings | 2.54 mm pitch, 0.64 mm square pin, recommended hole 1.1 mm. |

## Gate status
Project copy of the kit log with paths: `Gate_Log.csv`. Bench plan: `BRINGUP.md`. Review notes: `DESIGN_REVIEW.md`.

| Gate | Status | Evidence |
|---|---|---|
| 01 Access | PASS | Native libraries/documents created, saved, closed, reopened, read back: `evidence/G01_*_readback_after_reopen.txt`. Local mode, no credentials, no cloud. |
| 02 Project | PASS | `STM32F405_RevA.PrjPcb` + project-local SchLib/PcbLib; kit files untouched; Altium Footprint Comparison: 39/39 matched to the project PcbLib (`evidence/G03_footprint_comparison_report.html`). |
| 03 Parts | BLOCKED (order codes) | Pad-by-pad check vs drawings PASS (`evidence/G01_footprint_check.txt`); symbol pins = footprint pads (`evidence/G02_symbol_footprint_mapping_check.txt`); BOM MPNs = kit Parts.csv for every ref. Open: passive MPNs (SELECT), exact LTST-C190KGKT drawing. |
| 04 Power | PASS (first-pass calculation, not measured) | Connections as before (netlist-confirmed). Budget `evidence/G04_power_budget.txt` (`automation/power_budget.py`, DS8626/DS39724 values): worst case 107 mA on board, LDO rise 43 C at 5.5 V, **accessory budget 100 mA combined J3+J4**, USB 2.0 default 500 mA assumed (Rd only). No TVS/fuse/OVP in baseline: residual risk in `DESIGN_REVIEW.md`. Not measured. |
| 05 Clock | PASS (provisional TUNE values) | CL 10 pF, C5=C6=10 pF (~5 pF stray), gm_crit 0.58 mA/V < 1 mA/V; no foreign copper under Y1 on any layer. Tune C5/C6/R10 on hardware (BRINGUP gate 19). |
| 06 Schematic / ERC | PASS with 1 reviewed warning | `evidence/G06_compile_violations.csv`: BOOT0 "no driving source" — passive pull-down R5 is the intended source. 40 targeted No-ERC. |
| 07 Nets | PASS | Protel netlist -> `check_connectivity.py` MATCH, 118 endpoints / 24 nets / 40 intentional opens (`evidence/G07_*`). |
| 08 Transfer | PASS | ECO 39 components / 24 nets; pad nets MATCH (`evidence/G08_*`). |
| 09 Mechanics | PASS (fab rules TBC) | 78.0 x 52.0 mm, R2.5 corners, 4 x 3.2 NPTH at (4.2/73.8, 4.2/47.8); Top / L2_GND / L3_VDD_3V3 / Bottom, 1 oz; dielectric heights are Altium defaults: order the fab's standard 1.6 mm 4-layer. Rules as listed in DESIGN_REVIEW open items; vias tented by rule `SolderMask_Vias_Tented` (-0.30 mm, IsVia) with `SolderMaskExpansion` scoped `not IsVia`. |
| 10 Placement | BLOCKED (3D check needs vendor models) | Placement read back = plan (`automation/placed_readback.txt`). Decoupling/oscillator loops and 1:1 east-edge connector access reviewed. 3D/collision check NOT RUN: footprints carry no vendor 3D bodies (STEP shows bare board). |
| 11 Routing | PASS | 164 tracks / 49 vias, 45-degree, hand-planned (`automation/layout.py`). Checker 0 errors (`evidence/G11_layout_checker_result.txt`), self-test catches injected short/open/angle (`evidence/G11_layout_checker_selftest.txt`). No outer pours -> repour N/A. NRST bottom segment moved from y 27.0 to 25.2 (off Y1) at 23:15. |
| 12 DRC | PASS | Batch DRC incl. Un-Routed Net: 0 violations / 0 warnings (`evidence/G12_DRC_report.txt`, OutJob HTML `evidence/G12_DRC_OutJob_report.html`). |
| 13 Reopen | PASS | Final board (23:15 save) closed and reopened from disk: DRC 0/0 (`evidence/G13_DRC_after_save_close_reopen.txt`), pad nets byte-identical + MATCH (`evidence/G13_check_connectivity_after_reopen.txt`), copper readback = layout model, 164/164 tracks and 49/49 vias (`evidence/G13_copper_vs_model.txt`). No ECO after reopen. |
| 14 Handoff | BLOCKED (BOM order codes) | All outputs in `Project Outputs for STM32F405_RevA` (list below). BOM from the compiled project via DM API (`.../BOM/STM32F405_RevA_BOM.csv`); 12 of 26 lines still SELECT. |
| 15 Fabrication review | PASS (draft CAM; Gerber-viewer review pending) | `evidence/G15_cam_sanity_check.txt` (independent parse, `automation/cam_check.py`): outline 78x52, GTL/GP1/GP2/GBL, plane files negative, 162 top / 23 bottom mask openings (vias tented), drill 0.3 PTH x49, 1.1 PTH x15, 3.2 NPTH x4 at the specified centres, 4 plated slots. Gerber plot set: Altium template + the two plane layers (diff vs shipped copy: `evidence/G15_Fabrication.OutJob.as_shipped.txt`). |
| 16–20 Bench | NOT RUN | Needs hardware; procedure and record tables in `BRINGUP.md`, `bench/Rail_Readings.csv`. |

## Outputs (`Project Outputs for STM32F405_RevA`, generated 23:18–23:21 from the final board; schematic PDF 22:49, schematic unchanged since)
- `Schematic Prints.PDF` (A3, 1 sheet) — Assembly.OutJob "Documentation"
- `Fabrication.pdf` (composite PCB print) — Fabrication.OutJob "PDF"
- `AssemblyDrawing.pdf` (3D top view, assembly, layer prints incl. bottom) — Assembly.OutJob "AssemblyDrawing"
  - `AssemblyDrawing.pdf` and `Fabrication.pdf` were regenerated at 23:40–23:41 from the same saved board, with the selection cleared (the 23:18 copies showed a selected "5V IN" label). PcbDoc, SchDoc and both OutJobs were reported unmodified afterwards.
- `Gerber\` (GTL GP1 GP2 GBL GTS GBS GTP GBP GTO GBO GM1 GM13 GM15 GKO GPT GPB + REP/EXTREP/RUL/apr), `NC Drill\` (RoundHoles, SlotHoles, DRR) — draft, not released
- `IPC-2581 Files\`, `ASCII\`, `ExportSTEP\STM32F405_RevA.step`, `Pick Place\`, `Reports\DRC`, `Reports\FootprintComparison`
- `BOM\STM32F405_RevA_BOM.csv` (26 lines / 39 parts; produced by `Outputs.pas>BomExport` + grouping script; the template BOM medium ships disabled)

- `Copy of STM32F405_RevA.PcbDoc` (21:51) is a stale side-effect of an earlier Altium save prompt. It is not in the project; it is left in place for you to delete after review.

## Automation notes (lessons)
- PcbLib: add primitives with `Fp.AddPCBObject` only while `Fp` is NOT the current footprint, with coordinates relative to the footprint origin (0,0); making it current first caused primitives to be dropped on save.
- `Lib.RemoveComponent` matches by name: never keep two footprints with the same name.
- Setting pad paste-mask fields from script crashed ScriptingSystem.DLL: test-point paste suppression is done with a PCB rule instead.
- Compile reads the project's in-memory copy: after rebuilding the sheet by script, close the documents and the project and reopen from disk before compiling (`automation/fresh_compile.sh`). A rebuild without that left 25 stale duplicate parts in the compiler model even though the saved file was correct.
- Do not move schematic objects after placement (MoveByXY without modify notifications desynchronises the compiler); BuildSch applies the sheet offset at placement time.
- Schematic pins: the electrical hot spot is at Location + PinLength along the pin orientation (scratch test `automation/TestSch.pas`).

- PCB tracks/vias created by script must be registered with their net (`Net.AddPCBObject(Prim)` + `PCBM_BoardRegisteration`); setting `.Net` alone gave 128 false shorts.
- Plane layers added through `LayerStack_V7.InsertLayer` were ignored by connectivity until the document was reloaded from disk; after reload the master stack shows L2/L3 and DRC counts plane connections.
- `Board.MasterLayerStack` access crashed Altium (process exit). Avoid; reload instead.
- A script runtime error leaves the debugger paused and later X2 launches pop "another instance busy" boxes; dismiss, then `automation/stop.sh` (EditScript:Stop + close stale .pas editors) before the next run.
- An aborted script that called `PCBServer.PreProcess` leaves a command open and blocks saving; generated code now uses try/finally around PreProcess/PostProcess.
- Designators: set `C.NameAutoPosition := eAutoPos_Manual` and `C.Name.MoveToXY`; changing X/YLocation inside C.BeginModify/EndModify is reverted.
- The ECO dialog is modal and needed the user's focus to execute.

- DelphiScript units must use CRLF line endings (LF-only gave "Error in declaration block"); `ASM` is a reserved word.
- The shipped Fabrication.OutJob Gerber plot set omits internal plane layers: add their layer IDs (16842753, 16842754 from the ASCII export) or GP1/GP2 are not produced.
- Via tenting set through `IsTenting_*` did not persist; a solder-mask expansion rule scoped `IsVia` (-0.30 mm) does, and the mask Gerber proves it.
- PublishToPDF prompts "already exists. Overwrite?" (template PromptOverwrite): delete old PDFs before regenerating.
- `WorkspaceManager:OpenObject` from a script did not reopen the project; `Start-Process X2.EXE <PrjPcb>` against the running instance did.

## Next exact action
Design is complete through gate 15 (draft). Before ordering:
1. Open `Project Outputs for STM32F405_RevA\Gerber` + `NC Drill` in a Gerber viewer and check every layer against `Fabrication.pdf`.
2. Pick the fab, confirm its rules (silk 0.15, mask web, 0.3 drill, plated 0.6x1.2 slots, 1.6 mm 4-layer stack), update rules if needed and re-run DRC.
3. Replace the 12 SELECT BOM lines with exact order codes; confirm the LTST-C190KGKT drawing; decide on VBUS/CC protection.
4. Add vendor 3D models and run the 3D clearance check (gate 10).
Then build and follow `BRINGUP.md` (gates 16–20).
