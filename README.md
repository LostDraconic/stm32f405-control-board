# STM32F405 Embedded Control Board

**Niketh Nallamolu** · Electrical Engineering, Rensselaer Polytechnic Institute · 2026

I designed this STM32F405 board in Altium Designer to test SPI and I²C peripherals while keeping the SWD debugger connected. A USB-C input supplies 5 V to an AP2112K regulator, which powers the microcontroller at 3.3 V.

![USB-C input, 3.3 V regulator, STM32F405, debug and peripheral headers, and test points](assets/architecture.svg)

[Layout walkthrough](#layout-walkthrough) · [Bench procedure](docs/bring-up.md) · [Python voltage checker](check_rails.py)

## Layout walkthrough

I captured the schematic, placed the components and routed the PCB. I used Altium’s design rule checks (DRC) to refine the routing and labeled four test points for power and reset checks.

| Task | Design choice | Why it matters |
| --- | --- | --- |
| Trace a power fault | TP1 (5 V) and TP2 (3.3 V) share a ground reference at TP3 | Comparing both readings helps isolate a low input voltage from a regulator or load problem. |
| Check the MCU supply | Decoupling capacitors close to the MCU supply pins | Short connections between the supply pins, capacitors and ground help reduce loop inductance. |
| Debug with peripherals attached | Separate SWD, SPI and I²C headers and a reset test point (TP4) | The debugger can stay connected while a peripheral is under test. |

![Illustrative layout with USB-C power on the left, the MCU in the center and headers on the right](assets/layout.webp)

*AI-assisted layout illustration. The layer tabs in this earlier view are outdated. This portfolio excludes native Altium files, fabrication outputs and raw instrument captures.*

## First-prototype validation plan

I wrote a Python script to compare each measured rail voltage with its nominal value and flag readings outside the specified tolerance. For the first prototype, I plan to measure both rails under the same load, then use an oscilloscope to check for brief supply dips during startup. The [bench procedure](docs/bring-up.md) covers power, reset, SWD and peripheral checks.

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
