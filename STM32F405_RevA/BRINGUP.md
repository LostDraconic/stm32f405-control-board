# STM32F405 Control Board Rev A — Bring-up plan (bench gates 16–20)

Status: **plan only. No hardware exists yet and nothing below has been measured.**
Record every reading in `bench/Rail_Readings.csv` (a copy of the kit template) and in this file's tables, with date, instrument, board serial and load.

## Equipment
- Current-limited bench supply (5.0 V, limit 150 mA for first power) with a USB-C sink adapter or a breakout that exposes VBUS and GND. Do not use a laptop port for first power.
- DMM, a 2-channel scope (≥100 MHz, 10× probes with short ground springs), SWD probe with 3.3 V target sensing (ST-LINK/V3 or J-Link), and an SPI/I2C logic analyser.
- The known-good I2C device you will read (for example a sensor breakout powered from J4 3V3 with no pull-ups of its own), and a jumper wire for the SPI MOSI→MISO loopback.

## Before first power: unpowered inspection (gate 16, part 1)
1. Visual check under magnification:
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
| TP4 (NRST) | ~30–50 kΩ via the internal pull-up only when powered; unpowered: high | |
| J1 A5 / B5 (CC1/CC2) | 5.1 kΩ each, and **not** 0 Ω to each other | |
| TP1 to TP2 | not a short | |

## First power (gate 16, part 2)
1. **No accessories on J3/J4. SWD probe not connected.**
2. Supply 5.0 V, current limit 150 mA. Plug in **orientation A**:
   - Record the input current.
   - Expect about 10–40 mA after reset with the MCU erased and running on HSI. That figure is an estimate; investigate anything above 150 mA.
   - D1 PWR should light.
3. Unplug, flip the plug to **orientation B** and repeat. Both orientations must give the same current and the same LED behaviour, which proves that both CC pull-downs and both VBUS/GND pin pairs work.
4. If the limit trips:
   - Remove power.
   - Look for a short at C3 or C1, a reversed LED or a rotated U2.
   - Do not raise the limit.

| Orientation | VIN (V) | I_in (mA) | D1 | Notes |
|---|---|---|---|---|
| A | | | | |
| B | | | | |

## Rails (gate 17)
1. Measure TP1 and TP2 relative to TP3 with the DMM, at a documented load:
   - (a) no accessories;
   - (b) a 33 Ω 0.5 W resistor (≈100 mA) from a J3 3V3 pin to J3 GND, which is the published accessory budget.
2. Expected values:
   - TP2 3.25–3.35 V. DS39724 gives an output accuracy of ±1.5 % (98.5–101.5 %); add the DMM's own uncertainty to that.
   - TP1 within the source tolerance, minus cable drop.
3. On the scope, trigger on TP2 rising at plug-in, under both load (a) and load (b):
   - Record the rise time.
   - Record any overshoot.
   - Check for monotonic rise (the AP2112 has foldback current limiting, so start-up into a resistive load must be checked).
   - Capture TP1 at the same time for the plug-in overshoot.
4. Heating:
   - After 10 minutes at load (b), measure the U2 case temperature with a thermocouple or IR (emissivity noted).
   - The first-pass budget predicts a junction rise of ~33 °C at 5.0 V for the 107 mA on-board worst case (`evidence/G04_power_budget.txt`). Compare against that.

| Load | TP1 (V) | TP2 (V) | TP2 rise (µs) | Overshoot (mV) | U2 case (°C) | T_ambient (°C) |
|---|---|---|---|---|---|---|
| (a) none | | | | | | |
| (b) 33 Ω on J3 3V3 | | | | | | |

## Reset, boot straps and SWD (gate 18)
1. Scope TP4 (NRST):
   - At power-up it should rise with the C4 100 nF / internal pull-up time constant (~3–5 ms), then stay high.
   - Pressing SW1 should hold it < 0.3 V. Releasing it should return to 3.3 V without bounce.
2. Measure BOOT0 at U1.60 (via R5) and BOOT1/PB2 at U1.28 (via R8): both ≈0 V, so the MCU boots from main flash.
3. Connect the SWD probe to J2. The pins are 1 SWDIO, 2 SWCLK, 3 NRST, 4 VTref (3V3), 5 GND, which is **a custom pinout**: check the probe's cable pinout first.
4. Read the IDCODE / DBGMCU_IDCODE. STM32F405 parts are expected to report DEV_ID 0x413. That value is from memory and is not in DS8626: confirm it in the RM0090 DBGMCU section.
5. Test "connect under reset" through J2.3.

| Check | Expected | Result |
|---|---|---|
| NRST release after power-up | clean single rise | |
| NRST with SW1 pressed | < 0.3 V | |
| BOOT0 / PB2 | ≈ 0 V | |
| SWD DEV_ID | 0x413 | |

## Clocks (gate 19)
1. Flash a minimal program that toggles PB0 (D2 STAT) at 1 Hz on the **HSI** (16 MHz internal). This proves the core, flash and GPIO, independent of Y1.
2. Switch to the **HSE** (8 MHz crystal, Y1) and set MCO1 or MCO2 to output it if a free pin is reachable, or measure the PB0 toggle period. Checks:
   - HSE start-up time: set HSERDY timeout to ≥ 100 ms and log the actual start-up time.
   - The frequency error (ppm) against a counter.
   - Drive level: measure with a low-capacitance (<1 pF) or current probe across R10. The ABM3B limit is 100 µW max (10 µW typ).
3. C5/C6 (10 pF) and R10 (0 Ω) are **TUNE** parts. If the measured frequency is high, increase C5/C6. If the drive level is above the limit, fit R10 at a few hundred ohms and re-measure.
4. Then run the PLL at 168 MHz and check that D2 still toggles at the expected rate.

| Clock | Expected | Measured |
|---|---|---|
| PB0 on HSI | 1 Hz ±1 % | |
| HSE frequency | 8.000 MHz ±(10 + 10) ppm | |
| HSE start-up | < 2 ms typ (DS8626 Table 32) | |
| Crystal drive | < 100 µW | |

## Interfaces with SWD attached (gate 20)
1. **SPI1 on J3**:
   - Jumper J3.4 MOSI to J3.3 MISO and run a byte loopback at 1 MHz, then at 10 MHz.
   - On the logic analyser, check that CS (J3.1) idles high through reset (R9 10k pull-up) and goes low around each transfer.
   - Check that the SCK frequency and CPOL/CPHA match the configuration.
   - Measure the CS-to-first-SCK delay.
2. **I2C1 on J4**:
   - Run at **100 kHz first**. With 4.7 kΩ pull-ups the brief estimates a ~400 ns rise time at 100 pF, which fails the 300 ns fast-mode limit.
   - Read a known register, such as a WHO_AM_I or ID register of the chosen device, and compare it with that device's datasheet.
   - Measure the SCL/SDA rise time and the low level. If the accessory has its own pull-ups, compute the parallel value.
3. Run both buses together while the SWD debugger stays connected and halted/resumed, to confirm there are no SWD drop-outs.

| Test | Expected | Result |
|---|---|---|
| SPI loopback 1 MHz / 10 MHz | 0 byte errors in 10 000 | |
| CS idle during reset | high | |
| I2C ID register | value from device datasheet | |
| I2C rise time @ 100 kHz | < 1000 ns (standard mode) | |

## Stop conditions
At any of these, remove power and record what happened:
- input current above the limit;
- TP2 above 3.6 V;
- U2 too hot to touch;
- a smell, or discoloration;
- an SWD connection that drops when a bus starts.
