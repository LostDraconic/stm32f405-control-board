# STM32F405 Control Board Rev A — Design-review notes

Niketh Nallamolu | STM32F405 Control Board | Rev A. The native source is in this folder; the evidence is in `evidence/`.

## Three layout decisions to review

### 1. 4-layer stack with solid inner planes and no outer pours
- **What was chosen:** Top (signals and parts) / L2 GND plane / L3 VDD_3V3 plane / Bottom (a few signals), 1 oz copper, plane pull-back 0.5 mm.
- **How power reaches the parts:** every decoupling capacitor has its own via to L2 and its own via to L3, placed at its pad.
- **What was left out:** there is no copper pour on Top or Bottom, so there is no isolated copper and nothing to repour. L2 is unbroken under the clock and all signal routes.
- **Why:** an unbroken GND reference under every signal and a low-inductance return for each VDD pin pair. It also removes the "ground returns after final repour" risk at the source.
- **Cost / risk:**
  - A 4-layer board costs more than a 2-layer one.
  - The dielectric heights in the PcbDoc are Altium defaults, not a fab stack-up. Order the fab's standard 1.6 mm 4-layer build; no impedance control is required.
  - The LDO's heat path is through its pads and the planes, not through a top pour.
- **Check in review:** the GP1/GP2 Gerbers are negative images with thermal reliefs on plane-net pads and anti-pads elsewhere (`Project Outputs…/Gerber/*.GP1/.GP2`, `evidence/G15_cam_sanity_check.txt`).

### 2. USB-C power entry and LDO on the left edge, VBUS kept on the board's edge
- **Placement:**
  - J1's front face sits on the left board edge (x=0), with the port centreline at Y=35.
  - R1 and R2 (CC1/CC2 Rd, separate nets) are within 5 mm of the A5/B5 pads.
  - U2 is at (14.5,44), with C1 at VIN and C2 at VOUT.
- **VBUS_5V routing:**
  - From J1.A9/B9 to the LDO, as a 0.50 mm top-layer trunk (power rule 0.30 min / 0.50 preferred / 0.80 max).
  - Down the left edge at x=8.4 to TP1, so the 5 V test point and the reset/LED group share one probe area along the bottom.
- **Why:** the shortest input loop (J1 → C1 → U2 → C2), no 5 V copper near the MCU, and an obvious probing path.
- **Cost / risk:**
  - The long VBUS trunk to TP1 is a 5 V conductor along the edge. It is fine for a lab board, but it would need ESD/TVS placement next to J1 if protection is added.
  - The Rev A baseline has no TVS, fuse, OVP or reverse-feed protection. The residual risk and the default-current assumption are below.

### 3. East-side headers with bus-ordered escape
- **Header position:** J2 SWD, J3 SPI1 and J4 I2C1 all sit at X=63, each with pin 1 at the top (Y 47.5 / 31 / 12.5). The silk shows the function, the pin names and a pin-1 dot.
- **SPI routing:**
  - SPI1 (PA4–PA7, U1 pins 20–23) leaves the south side of U1.
  - It runs east as four parallel 0.20 mm tracks at y 12.2–14.0.
  - It jogs 45° up by 2.4 mm at x 46–48.4.
  - It turns north in a staircase at x 65.0–66.8, so each line reaches its J3 pin without crossing another.
- **I2C routing:** I2C1 (PB6/PB7, pins 58/59) leaves the north side, crosses the top of the board at y 49.4/50.0 and drops down at x 69.0/69.6 into J4.
- **SWD and NRST routing:**
  - SWDIO (PA13) runs on Top, up x=47.6 and then east into J2.1.
  - SWCLK (PA14) goes through one via to Bottom, up x=40.75 and then east into J2.2.
  - NRST runs on Bottom to J2.3, TP4 and SW1/C4.
- **Why:**
  - No bus crosses another.
  - All top-layer signals are referenced to unbroken L2 GND.
  - The three bottom-layer signals (SWCLK, NRST, STAT) are referenced to the solid L3 3V3 plane, which is tied to GND through the decoupling capacitors. This is acceptable for these slow or quasi-static lines, but worth confirming.
  - The connectors are 1:1 accessible from one board edge for cables.
- **Cost / risk:**
  - The SPI and I2C runs are long (~60 mm). That is acceptable at the planned ≤10 MHz SPI and 100 kHz I2C, but the edge rates should be checked on the bench.
  - The I2C pull-ups R6/R7 are near U1, not at J4. They are easy to remove when an accessory brings its own pull-ups.

## Power and source (gate 04)
All of this is in `evidence/G04_power_budget.txt`, calculated by `automation/power_budget.py` from DS8626 and DS39724 values. The assumptions are labelled in the script.

**Load and thermal:**
- The worst-case on-board 3V3 load is **107 mA**: U1 at 168 MHz with all peripherals uses 102 mA max at 85 °C; the LEDs and pull-ups add the rest.
- LDO dissipation is 0.18 W at 5.0 V and 0.235 W at 5.5 V. That is a junction rise of 33 °C and 43 °C on the 184 °C/W datasheet board.

**Accessory budget:**
- J3 + J4 3V3 combined: **100 mA**. This keeps the LDO junction ≤ 125 °C at 40 °C ambient with a 5.5 V input.
- The nameplate 600 mA and the connector ratings do not set this limit; the thermal budget does.

**Source:**
- The board uses Rd-only CC termination and reads no current advertisement, so the budget assumes the **USB 2.0 default (500 mA)**. The worst case with accessories is ~207 mA.
- 1.5 A / 3 A are not assumed, and USB compliance is not claimed.

**Start-up:**
- The U1 internal-regulator inrush is 160 / 200 mA (DS8626 Table 19).
- The AP2112 foldback limits current to 50 mA into a short. A heavy resistive accessory could slow start-up, so bench gate 17 checks this.

**Capacitance:**
- VBUS_5V carries 4.7 µF (≤ the 10 µF USB device limit).
- VDD_3V3 carries 13.8 µF.

**Not covered:**
- the HSE/PLL analog adder;
- real board thermal resistance;
- cable drop;
- protection parts.

## Clock (gate 05)
- **Load caps:** CL 10 pF, C0 ≤ 7 pF, ESR ≤ 200 Ω. That gives C5 = C6 = 2 × (CL − C_stray) = 10 pF, assuming ~5 pF stray.
- **Oscillator gain:** gm_crit = 4 × ESR × (2πf)² × (C0 + CL)² ≈ 0.58 mA/V, below the DS8626 Gmcritmax of 1 mA/V.
- **Values to tune on the bench:** C5, C6 and R10 are marked TUNE (see BRINGUP gate 19).
- **Layout:**
  - Y1 sits 3–6 mm from PH0/PH1, and its case pads go straight to L2 GND vias.
  - No foreign-net copper runs under the Y1 body (22.0–27.0 × 26.9–30.1 mm) on any layer.
  - That was fixed during this review: the NRST bottom-layer segment that ran at y=27.0, along the crystal's lower edge, was moved to y=25.2.
  - The move was re-checked by `automation/layout.py` (0 errors) and by Altium DRC 0/0 after reopen.
  - The copper readback matches the model exactly (`evidence/G13_copper_vs_model.txt`).

## I2C
- With 4.7 kΩ pull-ups and 100 pF, the rise time is ≈ 0.8473 × R × C ≈ 398 ns. That is above the 300 ns fast-mode limit, so run at 100 kHz standard mode first.
- Recalculate with the real cable, the device capacitance and any parallel pull-ups.

## Reconciliation with the illustration and kit
- **What the illustration was used for:** the AI-assisted illustration was used only for the general arrangement:
  - USB on the left;
  - the MCU in the centre;
  - the headers on the right in the order SWD, SPI, I2C;
  - the test points along the bottom.
- **What was not taken from it:** copper, values, dimensions and stack-up.
- **Where values come from:** the outline (78 × 52 mm), the hole positions, the header X, the TP positions and the U1/J1 positions are taken from the master prompt, which overrides the illustration.
- **Footprints:** derived from the manufacturer drawings (`STATUS.md` table). U1 is IPC-7351B nominal from DS8626 Table 92, because DS8626 Rev 12 has no LQFP64 land example.
- **BOM against the kit:**
  - The BOM matches the kit `Parts.csv` for every reference (`evidence/G14_STM32F405_RevA_BOM.csv`).
  - TP1–TP4 have no MPN by design (PCB ONLY).
  - The passives remain "SELECT": each still needs an exact order code.

## Open items before ordering
1. **Choose the fab and confirm its rules:**
   - silk-to-mask / silk-to-silk 0.15 mm;
   - mask web;
   - 0.3 mm drill / 0.6 mm via;
   - plated slots 0.6 × 1.2 mm for the J1 stakes;
   - its 1.6 mm 4-layer stack.
2. **Pick exact passive MPNs:**
   - X7R or C0G as listed;
   - check the DC-bias capacitance of C3 and C12/C13 (≥ 4.7 µF effective for C3, and 2.2 µF ESR < 2 Ω for VCAP).
3. **D1/D2:** confirm the exact LTST-C190KGKT drawing. The family sheets were used, and the official KGKT PDF was blocked.
4. **Decide on input protection:** ESD/TVS on VBUS and CC, and a fuse or polyfuse. If any is added, update the schematic, the BOM, the connectivity baseline and this note together.
5. **Add vendor 3D models:** they are needed for a real 3D/collision check. Gate 10's 3D part is NOT RUN, because the STEP export shows the bare board and pads only.
6. **Review the draft CAM in a Gerber viewer** before upload. The Altium outputs and the Python sanity parse agree on the outline, holes, layers and polarity.
