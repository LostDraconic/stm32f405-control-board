"""Compare the Altium PcbLib readback (written by DiagLib.pas DumpViaBoard after reopen)
with land-pattern values taken from the manufacturer drawings recorded in STATUS.md.
Usage: python check_footprints.py readback_pcblib.txt   -> exit 0 if every pad matches."""
import re, sys

def lqfp():
    e = {}
    for n in range(1, 17):  e[str(n)] = (-5.70, 3.75 - 0.5 * (n - 1), 1.50, 0.30, 0)
    for n in range(17, 33): e[str(n)] = (-3.75 + 0.5 * (n - 17), -5.70, 0.30, 1.50, 0)
    for n in range(33, 49): e[str(n)] = (5.70, -3.75 + 0.5 * (n - 33), 1.50, 0.30, 0)
    for n in range(49, 65): e[str(n)] = (3.75 - 0.5 * (n - 49), 5.70, 0.30, 1.50, 0)
    return e

def header(n):
    return {str(i): (0.0, -(i - 1) * 2.54, 1.70, 1.70, 1.10) for i in range(1, n + 1)}

def chip(px, w, h):
    return {'1': (-px, 0, w, h, 0), '2': (px, 0, w, h, 0)}

EXPECT = {  # name: {pad: (x, y, sx, sy, hole)} in mm
    'LQFP64_10x10mm_P0.5mm': lqfp(),
    'SOT25_Diodes': {'1': (-0.95, -1.25, .55, .90, 0), '2': (0, -1.25, .55, .90, 0), '3': (0.95, -1.25, .55, .90, 0),
                     '4': (0.95, 1.25, .55, .90, 0), '5': (-0.95, 1.25, .55, .90, 0)},
    'GCT_USB4125-GF-A-0190': {'B12': (-2.75, 6.48, .80, 1.2, 0), 'B9': (-1.52, 6.48, .76, 1.2, 0), 'A5': (-0.50, 6.48, .70, 1.2, 0),
                              'B5': (0.50, 6.48, .70, 1.2, 0), 'A9': (1.52, 6.48, .76, 1.2, 0), 'A12': (2.75, 6.48, .80, 1.2, 0),
                              'SH1': (-4.32, 2.60, 1.1, 1.7, 0.6), 'SH2': (4.32, 2.60, 1.1, 1.7, 0.6),
                              'SH3': (-4.32, 6.40, 1.1, 1.7, 0.6), 'SH4': (4.32, 6.40, 1.1, 1.7, 0.6)},
    'PinHeader_1x04_P2.54mm_Vertical': header(4),
    'PinHeader_1x05_P2.54mm_Vertical': header(5),
    'PinHeader_1x06_P2.54mm_Vertical': header(6),
    'XTAL_Abracon_ABM3B_5.0x3.2mm': {'1': (-2, -1.2, 1.8, 1.2, 0), '2': (2, -1.2, 1.8, 1.2, 0), '3': (2, 1.2, 1.8, 1.2, 0), '4': (-2, 1.2, 1.8, 1.2, 0)},
    'SW_Omron_B3U-1000P': {'1': (1.7, 0, .8, 1.7, 0), '2': (-1.7, 0, .8, 1.7, 0)},
    'LED_0603_LiteOn_LTST-C190': {'1': (-0.75, 0, .8, .8, 0), '2': (0.75, 0, .8, .8, 0)},
    'R_0603_1608Metric': chip(0.825, .95, .95),
    'C_0603_1608Metric': chip(0.825, .95, .95),
    'C_0805_2012Metric': chip(1.00, 1.15, 1.45),
    'C_1206_3216Metric': chip(1.50, 1.25, 1.80),
    'TestPoint_Pad_D1.5mm': {'1': (0, 0, 1.5, 1.5, 0)},
}

def main(path):
    got, cur = {}, None
    for line in open(path, encoding='utf-8', errors='replace'):
        m = re.match(r'FOOTPRINT (\S+)', line)
        if m: cur = m.group(1); got[cur] = {}; continue
        m = re.match(r'\s+pad (\S+) x=(\S+) y=(\S+) sx=(\S+) sy=(\S+) hole=(\S+) slotlen=(\S+) holetype=(\d+)', line)
        if m and cur:
            got[cur][m.group(1)] = tuple(float(v) for v in m.group(2, 3, 4, 5, 6)) + (m.group(7), m.group(8))
    bad = 0
    for fp, pads in EXPECT.items():
        if fp not in got: print('MISSING FOOTPRINT', fp); bad += 1; continue
        g = got[fp]
        if set(g) != set(pads):
            print('PAD SET MISMATCH', fp, sorted(set(pads) ^ set(g))); bad += 1
        for p, ex in pads.items():
            if p not in g: continue
            if any(abs(a - b) > 0.0015 for a, b in zip(g[p][:5], ex)):
                print('GEOMETRY MISMATCH', fp, p, 'got', g[p][:5], 'expected', ex); bad += 1
        print('OK ' if bad == 0 else '.. ', fp, len(g), 'pads')
    extra = set(got) - set(EXPECT)
    if extra: print('EXTRA FOOTPRINTS', sorted(extra)); bad += 1
    print('RESULT', 'PASS' if bad == 0 else 'FAIL (%d issues)' % bad)
    return 0 if bad == 0 else 1

if __name__ == '__main__':
    sys.exit(main(sys.argv[1]))
