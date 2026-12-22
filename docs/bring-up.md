# Bring-up guide

[Back to the board overview](../README.md)

This procedure uses the labels on the Rev A silkscreen and in the [schematic](../STM32F405_RevA/Project%20Outputs%20for%20STM32F405_RevA/Schematic%20Prints.PDF). The [Rev A bring-up plan](../STM32F405_RevA/BRINGUP.md) has the expected values and the tables to record each reading. Confirm supply limits and reference points against the schematic before connecting equipment.

## Follow the power path

1. **Unpowered board.** Inspect connector orientation and solder joints. Check for persistent low resistance between each rail and ground. Allow time for capacitors to charge before interpreting a continuity beep.
2. **Input.** Disconnect peripherals and use one current-limited source. Select the limit from the expected board load. If the supply enters current limit, stop and investigate before raising it.
3. **Regulator.** Reference the meter to ground (TP3). Record the input (TP1) and output (TP2) under the same load. With a normal input and a low output, check regulator enable, output loading and assembly around the regulator.
4. **Transient response.** Probe near an MCU supply capacitor with a short ground spring. Trigger on startup or a repeatable load change. Record the minimum voltage, recovery time, probe setting and bandwidth. A meter reading can miss a brief dip.
5. **Reset and debug.** Check NRST at TP4 during reset and release. Confirm target reference voltage and ground at the probe before attempting to read the device ID over SWD.

## Isolate interface faults

| Header | Signals | First diagnostic |
| --- | --- | --- |
| J2 · SWD | PA13 / SWDIO, PA14 / SWCLK, NRST | Check reset release and clock activity during attach. J2 has a custom pinout (1 SWDIO, 2 SWCLK, 3 NRST, 4 3V3, 5 GND), so check the probe cable first. |
| J3 · SPI | PA4 / CS, PA5 / SCK, PA6 / MISO, PA7 / MOSI | Trigger on chip select and compare clock polarity and sampling edge with the peripheral specification. |
| J4 · I²C | PB6 / SCL, PB7 / SDA | Check idle levels and the address acknowledgement. Include peripheral pull-ups when evaluating rise time. |

## Interpret the CSV

Use one row per reading. Record the load condition in the rail name if a rail is measured more than once. The comparison is inclusive at both limits.

`abs(measured_v - nominal_v) <= tolerance_v`

Choose limits from the rail requirements and account for instrument uncertainty. Keep scope captures with the test conditions separately. A passing DC check alone cannot establish ripple, startup behavior or bus functionality.
