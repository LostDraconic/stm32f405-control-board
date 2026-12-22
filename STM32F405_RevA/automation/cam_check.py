"""Independent sanity parse of Altium-generated Gerber/drill (draft). Usage: python cam_check.py"""
import re, os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'Project Outputs for STM32F405_RevA')
G = os.path.join(OUT, 'Gerber', 'STM32F405_RevA.')
def coords(f):
    s = open(G + f).read()
    dec = int(re.search(r'%FSLAX(\d)(\d)', s).group(2)); unit = 25.4 if '%MOIN*%' in s else 1.0
    pts = []; x = y = 0
    for m in re.finditer(r'(?:X(-?\d+))?(?:Y(-?\d+))?D0?([123])\*', s):
        if m.group(1): x = int(m.group(1)) / 10**dec * unit
        if m.group(2): y = int(m.group(2)) / 10**dec * unit
        pts.append((x, y, m.group(3)))
    return s, pts
print('CAM sanity check of Altium-generated draft Gerbers/drill (independent Python parse)')
s, pts = coords('GM1')
xs = [p[0] for p in pts]; ys = [p[1] for p in pts]; x0, y0 = min(xs), min(ys)
print('GM1 (Mechanical 1 = board outline) extents: %.3f x %.3f mm' % (max(xs) - x0, max(ys) - y0))
for f, desc in (('GKO','keep-out (empty expected)'),('GTL','top copper'),('GP1','L2_GND plane'),('GP2','L3_VDD_3V3 plane'),('GBL','bottom copper'),
                ('GTS','top mask openings'),('GBS','bottom mask openings'),('GTP','top paste'),('GBP','bottom paste'),('GTO','top silk'),('GBO','bottom silk')):
    s, p = coords(f)
    print('  %-4s %-26s flashes=%3d draws=%4d polarity=%s' % (f, desc, sum(1 for q in p if q[2]=='3'), sum(1 for q in p if q[2]=='1'), 'Negative' if 'FilePolarity,Negative' in s else 'Positive'))
s, p = coords('GTS')
fl = [(x - x0, y - y0) for x, y, c in p if c == '3']
for h in [(4.2,4.2),(73.8,4.2),(4.2,47.8),(73.8,47.8)]:
    print('  NPTH %s mask opening on top: %s' % (h, any(abs(a-h[0]) < 0.05 and abs(b-h[1]) < 0.05 for a, b in fl)))
d = open(os.path.join(OUT, 'NC Drill', 'STM32F405_RevA-RoundHoles.TXT')).read()
fm = re.search(r'FILE_FORMAT=(\d):(\d)', d); i, dd = int(fm.group(1)), int(fm.group(2))
tools = {}; cur = None; hits = {}; X = Y = None; plated = {}
mode = None
for ln in d.splitlines():
    if ln.startswith(';TYPE='): mode = ln[6:]
    m = re.match(r'^T(\d+)F\d+S\d+C([\d.]+)', ln)
    if m: tools[int(m.group(1))] = round(float(m.group(2)) * 25.4, 3); plated[int(m.group(1))] = mode; continue
    m = re.match(r'^T(\d+)$', ln)
    if m: cur = int(m.group(1)); continue
    m = re.match(r'^(?:X(\d+))?(?:Y(\d+))?$', ln)
    if m and cur and (m.group(1) or m.group(2)):
        if m.group(1): X = int(m.group(1).ljust(i + dd, '0')) / 10**dd * 25.4
        if m.group(2): Y = int(m.group(2).ljust(i + dd, '0')) / 10**dd * 25.4
        hits.setdefault(cur, []).append((X, Y))
print('round drill tools (mm, type):', {k: (v, plated[k]) for k, v in tools.items()}, ' hits:', {k: len(v) for k, v in hits.items()})
print('NPTH hits relative to outline origin:', [(round(a-x0,2), round(b-y0,2)) for a, b in hits.get(4, [])])
sl = open(os.path.join(OUT, 'NC Drill', 'STM32F405_RevA-SlotHoles.TXT')).read()
print('slot file: routed slots (M15..M16) =', sl.count('M15'), ' tools:', re.findall(r'T(\d+)F\d+S\d+C([\d.]+)', sl))
