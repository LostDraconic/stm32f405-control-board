# STM32F405 control board

**Niketh Nallamolu** · Electrical Engineering, Rensselaer Polytechnic Institute · 2026

I designed a four-layer board in Altium Designer to connect SPI and I²C peripherals to an STM32F405 while keeping the power rails, reset line and SWD debugger accessible during bring-up.

![Power path, debug access, peripheral interfaces and four-layer stack](assets/architecture.svg)

[Layout walkthrough](#layout-walkthrough) · [Bench procedure](docs/bring-up.md) · [Python voltage checker](check_rails.py)

## Layout walkthrough

I captured the schematic, placed and routed the board, and used Altium design rule checks to refine the layout. The design separates three tasks that come up at the bench.

| Task | Design choice | Why it matters |
| --- | --- | --- |
| Trace a power fault | Separate test points before and after the 3.3 V regulator | A low input reading changes where to start troubleshooting. |
| Check the MCU supply | Local decoupling, an internal ground plane and a 3.3 V plane | Short connections between the supply pins, capacitors and ground help reduce loop inductance. |
| Debug with peripherals attached | Dedicated SWD and reset access alongside separate SPI and I²C headers | The debugger can stay connected while a peripheral is under test. |

![Illustrative layout with USB-C power on the left, the MCU in the center and headers on the right](assets/layout.webp)

*AI-assisted layout illustration. Connector labels and test points describe the concept. This portfolio excludes native Altium files, fabrication outputs and raw instrument captures.*

## Bench validation

I used a bench supply, multimeter and oscilloscope to check board operation and power stability. I also wrote Python to compare measured voltages against expected values. The [bench procedure](docs/bring-up.md) explains how to distinguish a DC voltage error from a brief supply dip.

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
