# Rev A bench guide

[Board overview](../README.md) · [Schematic PDF](../STM32F405_RevA/Project%20Outputs%20for%20STM32F405_RevA/Schematic%20Prints.PDF) · [Test procedure and recording tables](../STM32F405_RevA/BRINGUP.md)

**Planned tests.** The board has yet to be fabricated. This guide maps the schematic labels to the checks I’ll run on the first prototype. Confirm the supply limits and probe references against the schematic before connecting equipment.

## Test points

| Point | Signal | What to check |
| --- | --- | --- |
| TP1 | VBUS_5V | USB-C input at the board |
| TP2 | VDD_3V3 | Regulator output under the same load as TP1 |
| TP3 | GND | Common reference for both readings |
| TP4 | NRST | Reset assertion and release |

## Follow the power path

1. **Unpowered board.** Inspect connector orientation and solder joints. Check for persistent low resistance between each rail and ground. Allow time for capacitors to charge before interpreting a continuity beep.
2. **Input.** Disconnect peripherals and use one current-limited source. Select the limit from the expected board load. If the supply enters current limit, stop and investigate before raising it.
3. **Regulator.** Reference the meter to ground (TP3). Record the input (TP1) and output (TP2) under the same load. With a normal input and a low output, check regulator enable, output loading and assembly around the regulator.
4. **Transient response.** Probe near an MCU supply capacitor with a short ground spring. Trigger on startup or a repeatable load change. Record the minimum voltage, recovery time, probe setting and bandwidth. A meter reading can miss a brief dip.
5. **Reset and debug.** Check NRST at TP4 during reset and release. Confirm target reference voltage and ground at the probe before attempting to read the device ID over SWD.

## Header pinouts

Pin 1 is at the top of each header in the PCB layout. **J2 uses a custom pinout.** Check the probe cable before connecting it. Pin 4 is the target voltage reference.

| Header | Pins in order | First check |
| --- | --- | --- |
| J2 · SWD | 1 SWDIO (PA13), 2 SWCLK (PA14), 3 NRST, 4 VTref, 5 GND | Check reset release and clock activity when the probe connects. |
| J3 · SPI1 | 1 CS (PA4), 2 SCK (PA5), 3 MISO (PA6), 4 MOSI (PA7), 5 3.3 V, 6 GND | Trigger on chip select. Compare clock polarity and sampling edge with the device specification. |
| J4 · I²C1 | 1 SCL (PB6), 2 SDA (PB7), 3 3.3 V, 4 GND | Check idle levels and address acknowledgment. Account for any pull-ups on the peripheral when measuring rise time. |

## Record and check the voltages

Save a copy of the [CSV template](../STM32F405_RevA/bench/Rail_Readings.csv) as `readings.csv` in the repository root. Fill in `tolerance_v` and `measured_v` for each rail, using volts for both. The blank template is for data collection. To try the checker without hardware, use [synthetic.csv](../examples/synthetic.csv).

```sh
python check_rails.py readings.csv
```

Use one row per reading and include the load condition in the rail name when repeating a measurement. The [checker](../check_rails.py) accepts both endpoints of the tolerance range.

`abs(measured_v - nominal_v) <= tolerance_v`

Choose limits from the rail requirements and account for instrument uncertainty. Record startup and ripple separately with the scope settings and test conditions. The CSV comparison covers only the recorded DC voltages.
