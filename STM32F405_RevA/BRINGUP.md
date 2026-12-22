# Rev A bring-up plan

[Board overview](../README.md) · [Header pinouts and test points](../docs/bring-up.md) · [Verification status](STATUS.md) · [Schematic PDF](Project%20Outputs%20for%20STM32F405_RevA/Schematic%20Prints.PDF)

**Awaiting the first prototype.** Checks 16–20 cover power, reset, SWD, clocks and peripheral communication. The values below are targets and estimates. The measurement fields are blank until hardware is available.

Record the date, board serial number, instruments and load for each run. Enter DC rail readings in a copy of the [CSV template](bench/Rail_Readings.csv) and use the tables below for the remaining results. Review the [stop conditions](#stop-conditions) before testing.

## Equipment

- Current-limited bench supply (5.0 V, limit 150 mA for first power) with a USB-C sink adapter or a breakout that exposes VBUS and GND. Do not use a laptop port for first power.
- DMM, a 2-channel scope (≥100 MHz, 10× probes with short ground springs), SWD probe with 3.3 V target sensing (ST-LINK/V3 or J-Link), and an SPI/I²C logic analyzer.
- A known-good I²C device with a documented ID register and a jumper for the SPI loopback from MOSI to MISO.

## 16A · Unpowered inspection

1. Inspect the assembly under magnification.
   - U1 pin 1 is at the silk dot, upper-left.
   - The J1 shell stakes are soldered.
   - Y1 pin 1 is at its marked corner.
   - The D1/D2 cathodes (pin 1) sit on the GND side, following the silk polarity mark.
   - There are no bridges on the U1 0.5 mm pitch.
2. Resistance to TP3 (GND), with the DMM on Ω and both polarities. Expected values are for a healthy board, not measurements.

| From | Expect | Measured |
|---|---|---|
| TP1 (VBUS_5V) | > 10 kΩ after the C1 charge settles | |
| TP2 (VDD_3V3) | > 1 kΩ (the MCU and pull-ups load it) | |
| TP4 (NRST) | High when unpowered. The 30–50 kΩ internal pull-up applies when powered. | |
| J1 A5 / B5 (CC1/CC2) | 5.1 kΩ each, and **not** 0 Ω to each other | |
| TP1 to TP2 | not a short | |

## 16B · First power

1. **No accessories on J3/J4. SWD probe not connected.**
2. Supply 5.0 V, current limit 150 mA. Connect the plug in **orientation A**.
   - Record the input current.
   - Expect about 10–40 mA after reset with the MCU erased and running on HSI. This is an estimate. Investigate if the supply reaches the 150 mA limit.
   - D1 PWR should light.
3. Unplug, flip the plug to **orientation B** and repeat. Compare the input current and power LED behavior in both orientations. Record any difference and check the CC, VBUS and ground connections separately.
4. If the supply reaches the current limit, take these steps.
   - Remove power.
   - Look for a short at C3 or C1, a reversed LED or a rotated U2.
   - Do not raise the limit.

| Orientation | VIN (V) | I_in (mA) | D1 | Notes |
|---|---|---|---|---|
| A | | | | |
| B | | | | |

## 17 · Power rails

1. Measure TP1 and TP2 relative to TP3 with the DMM, under both load conditions.
   - (a) no accessories.
   - (b) a 33 Ω 0.5 W resistor (≈100 mA) from a J3 3V3 pin to J3 GND, which is the published accessory budget.
2. Compare each reading with its expected range.
   - TP2 3.25–3.35 V. DS39724 gives an output accuracy of ±1.5 % (98.5–101.5 %). Account for the meter’s uncertainty.
   - TP1 within the source tolerance, minus cable drop.
3. On the scope, trigger on TP2 rising at plug-in, under loads (a) and (b).
   - Record the rise time.
   - Record any overshoot.
   - Check for monotonic rise (the AP2112 has foldback current limiting, so start-up into a resistive load must be checked).
   - Capture TP1 at the same time for the plug-in overshoot.
4. Record the temperature.
   - After 10 minutes at load (b), measure the U2 case temperature with a thermocouple or IR (emissivity noted).
   - Record the ambient temperature and load current alongside the case temperature. The [power budget](evidence/G04_power_budget.txt) estimates junction rise at a board load of 107 mA before adding accessories. Keep that estimate separate from the measured case temperature under load (b).

| Load | TP1 (V) | TP2 (V) | TP2 rise (µs) | Overshoot (mV) | U2 case (°C) | T_ambient (°C) |
|---|---|---|---|---|---|---|
| (a) none | | | | | | |
| (b) 33 Ω on J3 3V3 | | | | | | |

## 18 · Reset, boot configuration and SWD

1. Observe TP4 (NRST) on the oscilloscope.
   - At power-up it should rise with the C4 100 nF / internal pull-up time constant (~3–5 ms), then stay high.
   - Pressing SW1 should hold it < 0.3 V. Releasing it should return to 3.3 V without bounce.
2. Measure BOOT0 at U1.60 (via R5) and BOOT1/PB2 at U1.28 (via R8): both ≈0 V, so the MCU boots from main flash.
3. Connect the SWD probe to J2. The pins are 1 SWDIO, 2 SWCLK, 3 NRST, 4 VTref (3V3), 5 GND, which is **a custom pinout**: check the probe's cable pinout first.
4. Read the DEV_ID field of DBGMCU_IDCODE. Confirm the provisional value of `0x413` against ST’s RM0090 reference manual for the selected device before using it as a pass criterion.
5. Test "connect under reset" through J2.3.

| Check | Expected | Result |
|---|---|---|
| NRST release after power-up | clean single rise | |
| NRST with SW1 pressed | < 0.3 V | |
| BOOT0 / PB2 | ≈ 0 V | |
| SWD DEV_ID | 0x413 (confirm in RM0090) | |

## 19 · Clocks

1. Flash a minimal program that toggles PB0 (D2 STAT) at 1 Hz on the **HSI** (16 MHz internal). This proves the core, flash and GPIO, independent of Y1.
2. Switch to the **HSE** (8 MHz crystal, Y1) and set MCO1 or MCO2 to output it if a free pin is reachable, or measure the PB0 toggle period. Record the following observations.
   - HSE start-up time: set HSERDY timeout to ≥ 100 ms and log the actual start-up time.
   - The frequency error (ppm) against a counter.
   - Crystal drive level. Confirm the measurement method for the fitted R10 value before testing. The ABM3B limit is 100 µW max (10 µW typ).
3. C5/C6 (10 pF) and R10 (0 Ω) are **TUNE** parts. If the measured frequency is high, increase C5/C6. If the drive level is above the limit, fit R10 at a few hundred ohms and re-measure.
4. Then run the PLL at 168 MHz and check that D2 still toggles at the expected rate.

| Clock | Expected | Measured |
|---|---|---|
| PB0 on HSI | 1 Hz ±1 % | |
| HSE frequency | 8.000 MHz ±(10 + 10) ppm | |
| HSE start-up | < 2 ms typ (DS8626 Table 32) | |
| Crystal drive | < 100 µW | |

## 20 · Interfaces with SWD attached

1. **SPI1 on J3**
   - Jumper J3.4 MOSI to J3.3 MISO and run a byte loopback at 1 MHz, then at 10 MHz.
   - On the logic analyzer, check that CS (J3.1) idles high through reset (R9 10k pull-up) and goes low around each transfer.
   - Check that the SCK frequency and CPOL/CPHA match the configuration.
   - Measure the CS-to-first-SCK delay.
2. **I²C1 on J4**
   - Run at **100 kHz first**. With 4.7 kΩ pull-ups the [rise time estimate](DESIGN_REVIEW.md#clock-and-bus-timing) is about 400 ns at 100 pF, above the 300 ns Fast-mode target.
   - Read a known register, such as a WHO_AM_I or ID register of the chosen device, and compare it with that device's datasheet.
   - Measure the SCL/SDA rise time and the low level. If the accessory has its own pull-ups, compute the parallel value.
3. Run both buses together while the SWD debugger stays connected and halted/resumed, to confirm there are no SWD drop-outs.

| Test | Expected | Result |
|---|---|---|
| SPI loopback 1 MHz / 10 MHz | 0 byte errors in 10 000 | |
| CS idle during reset | high | |
| I²C ID register | value from device datasheet | |
| I²C rise time @ 100 kHz | < 1000 ns (standard mode) | |

## Stop conditions

Remove power and document the result if any of these occur.

- Input current above the limit.
- TP2 above 3.6 V.
- U2 shows signs of overheating.
- Unusual odor or discoloration.
- SWD disconnects when a bus starts.
