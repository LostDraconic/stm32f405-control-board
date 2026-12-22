# Rev A design review

[Board overview](../README.md) · [Schematic](Project%20Outputs%20for%20STM32F405_RevA/Schematic%20Prints.PDF) · [Verification status](STATUS.md) · [Bench plan](BRINGUP.md)

I reviewed the saved Altium layout against the pin map, routing model and power budget. The main revision was a change to the reset trace under the crystal. The remaining questions involve component selection, the fabrication process and measurements on the first prototype.

## Moving the reset trace

My original notes said the area below the 8 MHz crystal was clear. When I checked the bottom layer, the reset trace ran just inside the lower edge of Y1. I shifted the horizontal segment of NRST from y = 27.0 mm to y = 25.2 mm to keep unrelated signals out of the oscillator area.

Y1 spans x = 22.0–27.0 mm and y = 26.9–30.1 mm. The revised 0.2 mm trace clears the body by about 1.6 mm. The crystal sits 3–6 mm from PH0 and PH1, with its case pads connected to the ground plane through vias.

I reran the [layout checker](evidence/G11_layout_checker_result.txt), reopened the project and repeated the [PCB design rule check](evidence/G13_DRC_after_save_close_reopen.txt). The [saved traces and vias](evidence/G13_copper_readback_after_reopen.csv) matched the [routing model](evidence/G13_copper_vs_model.txt).

## Placement and routing

### Power and ground

I routed most signals on the top layer over the continuous L2 ground plane. Three signals use the bottom layer for part of their routes. Their adjacent reference is the L3 supply plane.

| Layer | Use |
| --- | --- |
| Top | Components, power entry and most signals |
| L2 | Ground plane |
| L3 | 3.3 V plane |
| Bottom | Sections of SWCLK, NRST and STAT |

I placed the supply bypass capacitors close to the microcontroller pins, with vias at the pads to keep the connections short. The outer layers have no copper pours. The regulator dissipates heat through its pads and the board copper, so I’ll check heating under load.

The draft specifies 1 oz copper and a 0.5 mm plane setback. The dielectric thicknesses in Altium are defaults. I still need to confirm the fabricator’s 1.6 mm stackup. The [CAM report](evidence/G15_cam_sanity_check.txt) identifies GP1 and GP2 as negative plane layers.

### USB-C input

J1 and the AP2112K regulator sit together on the left edge. C1 sits at the regulator input and C2 at its output. R1 and R2 each connect to a separate CC pin within 5 mm of the connector pads.

A 0.50 mm trace connects J1 to the regulator and runs down the left edge to TP1. That keeps 5 V routing away from the microcontroller and puts the probe point next to the other test points.

Rev A has no TVS diode, fuse, overvoltage protection or reverse-feed protection. The choice of input protection is still open.

### Debug and peripheral headers

I lined up all three headers at x = 63 mm with pin 1 at the top. SPI leaves the bottom of the microcontroller and I²C leaves the top, so the buses reach their headers without crossing each other.

| Header | Route | What I’ll check on the bench |
| --- | --- | --- |
| J2 · SWD | PA13 carries SWDIO on top. PA14 carries SWCLK through a via to the bottom. NRST also connects to TP4, SW1 and C4. | Clock integrity and debugger access during reset and bus activity |
| J3 · SPI1 | PA4–PA7 run as four parallel 0.20 mm traces before turning toward J3. | Clock, chip select and loopback at 1 MHz and 10 MHz |
| J4 · I²C1 | PB6 and PB7 run across the top edge to J4. R6 and R7 sit near the MCU. | Rise time with the actual cable, device capacitance and any additional pull-ups |

The SPI and I²C runs are about 60 mm. I’ll check the signal edges on hardware. The [placement export](automation/placed_readback.txt) and [routing data](evidence/G13_copper_readback_after_reopen.csv) contain the coordinates.

## Power budget

I used the STM32F405 and AP2112K datasheet values in [power_budget.py](automation/power_budget.py). The [calculation](evidence/G04_power_budget.txt) estimates a 107 mA worst-case board load, including 102 mA for the MCU at 168 MHz and 85 °C with all peripherals enabled. The balance covers the LEDs and pull-ups.

| Input voltage | Regulator dissipation at 107 mA | Estimated junction rise |
| --- | --- | --- |
| 5.0 V | 0.182 W | 33.5 °C |
| 5.5 V | 0.235 W | 43.3 °C |

I used 184 °C/W from the regulator datasheet, a 40 °C ambient temperature and a 125 °C junction target. At 5.5 V input, the model allows about 210 mA in total. Subtracting 107 mA leaves 103 mA, which I rounded down to **100 mA shared by J3 and J4**.

The actual board temperature, cable drop, oscillator and PLL overhead, accessory current peaks and startup behavior still need bench checks.

- **USB input** — The board uses CC pull-downs and does not read the source’s current advertisement. The model assumes 500 mA is available. USB compliance remains unverified.
- **Startup** — The model uses 160 mA typical and 200 mA maximum for MCU regulator inrush. The AP2112K’s foldback behavior makes startup under load worth measuring.
- **Capacitance** — The design places 4.7 µF on VBUS and a nominal 13.8 µF on the 3.3 V rail.

## Clock and bus timing

**Crystal loading.** For the ABM3B crystal, the design uses a 10 pF load capacitance, a maximum shunt capacitance of 7 pF and a maximum ESR of 200 Ω. Assuming 5 pF of stray capacitance gives C5 = C6 = 2 × (10 − 5) pF = 10 pF. The estimated critical transconductance is 0.58 mA/V against a 1 mA/V limit. C5, C6 and R10 remain provisional until the clock tests.

**I²C rise time.** At an assumed 100 pF bus capacitance and 4.7 kΩ pull-ups, 0.8473 × R × C gives about 398 ns. That exceeds the 300 ns Fast-mode target. I’ll start at 100 kHz and measure the bus with the actual peripherals attached.

## Component and footprint references

The early AI-assisted concept image suggested the general placement of the USB-C port, MCU, headers and test points. The board outline, mounting holes and connector locations came from the design brief. I used the manufacturer drawings listed in the [reference table](STATUS.md#component-references) for footprints. For the LQFP-64 package I used IPC-7351B nominal dimensions derived from ST DS8626, Table 92.

The compiled [bill of materials](evidence/G14_STM32F405_RevA_BOM.csv) includes TP1–TP4 as bare PCB pads. They require no order codes.

## Before ordering

1. Confirm the stackup, 0.15 mm silkscreen clearances, solder mask web, 0.3 mm drills, 0.6 mm via pads and 0.6 × 1.2 mm plated slots with the fabricator.
2. Select exact part numbers for the 12 open BOM entries. Check effective capacitance under bias for C3 (at least 4.7 µF) and C12/C13 (2.2 µF with ESR below 2 Ω).
3. Verify the LTST-C190KGKT drawing for D1 and D2. The current review used family drawings.
4. Decide on ESD and fuse protection at J1. Reflect any changes in the schematic, BOM, layout and connectivity checks.
5. Add vendor 3D models and check mechanical clearances. The current STEP export shows the bare board.
6. Inspect the Gerber and drill layers in a viewer and compare them with the [fabrication drawing](Project%20Outputs%20for%20STM32F405_RevA/Fabrication.pdf).
