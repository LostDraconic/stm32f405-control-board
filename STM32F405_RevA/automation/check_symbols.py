"""Cross-check SchLib readback (readback_schlib.txt) against PcbLib readback
(readback_pcblib.txt) and the kit U1 pin map. Exit 0 when all checks pass."""
import csv, re, sys
sch, pcb, pinmap = sys.argv[1], sys.argv[2], sys.argv[3]
syms, cur = {}, None
for ln in open(sch, encoding='utf-8', errors='replace'):
    m = re.match(r'SYMBOL (\S+)', ln)
    if m: cur = m.group(1); syms[cur] = {'pins': {}, 'models': []}; continue
    m = re.match(r'\s+pin (\S+) name=(\S*) ', ln)
    if m: syms[cur]['pins'][m.group(1)] = m.group(2); continue
    m = re.match(r'\s+model PCBLIB (\S+) current=(\S+) links=(\d+)', ln)
    if m: syms[cur]['models'].append((m.group(1), m.group(2), m.group(3)))
fps, cur = {}, None
for ln in open(pcb, encoding='utf-8', errors='replace'):
    m = re.match(r'FOOTPRINT (\S+)', ln)
    if m: cur = m.group(1); fps[cur] = set(); continue
    m = re.match(r'\s+pad (\S+) ', ln)
    if m: fps[cur].add(m.group(1))
bad = 0
for s, d in sorted(syms.items()):
    if len(d['models']) != 1 or d['models'][0][1] != 'True' or d['models'][0][2] != '1':
        print('MODEL PROBLEM', s, d['models']); bad += 1; continue
    fp = d['models'][0][0]
    if fp not in fps: print('FOOTPRINT NOT IN PCBLIB', s, fp); bad += 1; continue
    pins = set(d['pins'])
    if pins != fps[fp]:
        print('PIN/PAD MISMATCH', s, fp, 'symbol-only', sorted(pins - fps[fp]), 'pad-only', sorted(fps[fp] - pins)); bad += 1
    else:
        print('OK  %-26s -> %-34s %d pins = %d pads' % (s, fp, len(pins), len(fps[fp])))
# U1 names vs ST pin names from the kit pin map (ST names; symbol may append an alternate function after '-')
u1 = syms.get('STM32F405RGT6', {'pins': {}})['pins']
rows = list(csv.DictReader(open(pinmap, encoding='utf-8-sig')))
for r in rows:
    nm = u1.get(r['Pin'])
    st = r['ST_pin'].replace('_', '-') if r['ST_pin'].startswith('PA0') else r['ST_pin']
    if nm is None: print('U1 PIN MISSING', r['Pin']); bad += 1
    elif not (nm == st or nm.split('-')[0] == st.split('-')[0] or nm.replace('_', '') == st.replace('_', '')):
        print('U1 NAME MISMATCH pin', r['Pin'], 'symbol', nm, 'pinmap', r['ST_pin']); bad += 1
print('U1 pins checked:', len(rows))
print('RESULT', 'PASS' if bad == 0 else 'FAIL (%d)' % bad)
sys.exit(0 if bad == 0 else 1)
