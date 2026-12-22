"""Gate 04 first-pass power/thermal budget. Datasheet values only; every assumption is labelled.
Run: python automation/power_budget.py  (writes nothing; tee to evidence/G04_power_budget.txt)"""
VOUT = 3.3
# --- datasheet values (reference/datasheets) ---
IDD_TYP, IDD_MAX85, IDD_MAX105 = 0.087, 0.102, 0.109   # DS8626 Table 20: Run, 168 MHz, ART on, all peripherals enabled (max at VDD 3.6 V)
IRUSH_TYP, IRUSH_MAX = 0.160, 0.200                     # DS8626 Table 19: inrush on internal regulator power-on
IVDD_ABS = 0.240                                        # DS8626 Table 12: total current into VDD lines
THJA_MCU = 46.0                                         # DS8626 Table 13: LQFP64
IQ_MAX = 80e-6                                          # DS39724: AP2112K-3.3 IQ 55 typ / 80 max uA
THJA_LDO = 184.0                                        # DS39724: SOT25 theta-JA, no heatsink, its test board
TJ_LDO_MAX = 150.0                                      # DS39724: operating junction temperature max
DROP_MAX_600 = 0.400                                    # DS39724: 3.3 V dropout max at 600 mA
VF_MIN = 1.8                                            # LTST-C190 family VF min at 20 mA (KGKT sheet still to confirm)
# --- assumptions (labelled, change to suit) ---
VIN_MIN, VIN_MAX = 4.75, 5.50   # vSafe5V window at a USB-C source; the board end can be lower after cable drop
TA_LAB = 40.0                   # warm bench ambient for the accessory budget
TJ_TARGET = 125.0               # 25 C margin under the LDO's 150 C operating maximum
I_USB_DEFAULT = 0.500           # USB 2.0 default current with Rd only and no advertised Type-C current
# --- on-board 3V3 loads, worst case ---
loads = [
    ('U1 STM32F405 Run 168 MHz, all peripherals, max @85 C', IDD_MAX85),
    ('D1 PWR LED via R3 1k: (3.3-VFmin)/1k', (VOUT - VF_MIN) / 1000),
    ('D2 STAT LED via R4 1k when on', (VOUT - VF_MIN) / 1000),
    ('R6/R7 4.7k I2C pull-ups, both lines held low', 2 * VOUT / 4700),
    ('R9 10k CS pull-up, CS driven low', VOUT / 10000),
    ('NRST internal pull-up (30k min) with SW1 pressed', VOUT / 30000),
]
tot = sum(v for _, v in loads)
print('Gate 04 first-pass power budget (datasheet values + labelled assumptions)\n')
for n, v in loads: print('  %-58s %7.2f mA' % (n, v * 1e3))
print('  %-58s %7.2f mA' % ('Total on-board 3V3 load (worst case)', tot * 1e3))
print('  %-58s %7.2f mA' % ('Typical (U1 87 mA typ, LEDs/pull-ups as above)', (tot - IDD_MAX85 + IDD_TYP) * 1e3))
print('\nLDO (AP2112K-3.3) thermal, PD = (VIN-3.3)*I + VIN*IQ, theta-JA %.0f C/W:' % THJA_LDO)
for vin in (5.0, VIN_MAX):
    pd = (vin - VOUT) * tot + vin * IQ_MAX
    print('  VIN %.2f V, I %.0f mA: PD %.3f W, rise %.1f C -> TJ %.1f C at TA %.0f C, %.1f C at TA 85 C' % (vin, tot*1e3, pd, pd*THJA_LDO, TA_LAB + pd*THJA_LDO, TA_LAB, 85 + pd*THJA_LDO))
pd_allow = (TJ_TARGET - TA_LAB) / THJA_LDO
print('\nPermissible accessory load (J3+J4 3V3 pins combined), TJ <= %.0f C at TA %.0f C -> PD <= %.3f W:' % (TJ_TARGET, TA_LAB, pd_allow))
for vin in (5.0, VIN_MAX):
    itot = (pd_allow - vin * IQ_MAX) / (vin - VOUT)
    print('  VIN %.2f V: total %.0f mA -> accessory budget %.0f mA' % (vin, itot * 1e3, (itot - tot) * 1e3))
print('  => publish 100 mA combined for J3+J4 (VIN 5.5 V case, rounded down).')
print('\nHeadroom: VIN_MIN %.2f V - 3.3 V = %.2f V vs dropout max %.0f mV at 600 mA -> OK; at the 100 mA accessory limit ~%.0f mA total.' % (VIN_MIN, VIN_MIN - VOUT, DROP_MAX_600 * 1e3, (tot + 0.1) * 1e3))
print('USB input: %.0f mA worst case incl. 100 mA accessories vs %.0f mA USB 2.0 default -> OK (no Type-C current advertisement is read).' % ((tot + 0.1 + IQ_MAX) * 1e3, I_USB_DEFAULT * 1e3))
print('MCU: VDD current %.0f mA < IVDD abs max %.0f mA (GPIO source current into accessories adds to this); PD ~%.2f W -> rise %.0f C (theta-JA %.0f C/W).' % (IDD_MAX85 * 1e3, IVDD_ABS * 1e3, 3.6 * IDD_MAX85, 3.6 * IDD_MAX85 * THJA_MCU, THJA_MCU))
print('Startup: U1 regulator inrush %.0f typ / %.0f max mA (DS8626 Table 19) is drawn while VDD rises; AP2112 has foldback (short-circuit 50 mA at VOUT=0),' % (IRUSH_TYP*1e3, IRUSH_MAX*1e3))
print('  so a heavy resistive accessory on 3V3 at plug-in can slow or stall start-up: verify the 3V3 rise on the bench with the intended accessories.')
caps_3v3 = 2.2 + 10 + 6 * 0.1 + 1.0
print('Capacitance: VBUS_5V %.1f uF (C1) <= 10 uF USB 2.0 device limit; VDD_3V3 %.1f uF (C2, C3, C7-C11, C14, C15) charged by the LDO.' % (4.7, caps_3v3))
print('\nNOT covered (needs measurement or a decision): HSE/PLL analog adder, actual board copper (4-layer GND plane likely beats the 184 C/W test board),')
print('  cable drop at the source minimum, peak accessory current, ESD/TVS, fuse, OVP and reverse feed (none fitted in Rev A baseline).')
