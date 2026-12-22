"""STM32F405 Rev A layout plan: placement + hand-planned 45-degree routes.

Board coordinates in mm, origin = board lower-left corner. Pad geometry comes from the
library readback (automation/readback_pcblib.txt), pad nets from the PCB after ECO
(evidence/G08_pcb_pad_nets_after_ECO.csv). The script checks copper clearance and
connectivity before anything is sent to Altium, then writes Place.pas and Route.pas.

Stack: L1 Top signals, L2 GND plane, L3 VDD_3V3 plane, L4 Bottom (a few crossings).
Plane connections: through-hole pads and vias of GND / VDD_3V3 connect to their plane.
"""
import math, re, sys, os
from collections import defaultdict

HERE = os.path.dirname(os.path.abspath(__file__))
BASE = os.path.dirname(HERE)
CLR = 0.20          # copper clearance rule
EDGE = 0.50         # copper to board edge (own margin)
VIA_D, VIA_H = 0.60, 0.30
PLANE_NETS = {'GND', 'VDD_3V3'}
BOARD_W, BOARD_H = 78.0, 52.0
HOLES = [(4.2, 4.2), (73.8, 4.2), (4.2, 47.8), (73.8, 47.8)]   # NPTH 3.2

# ---------------------------------------------------------------- library + nets
def load_fp():
    fp, cur = {}, None
    for ln in open(os.path.join(HERE, 'readback_pcblib.txt'), encoding='utf-8', errors='replace'):
        m = re.match(r'FOOTPRINT (\S+)', ln)
        if m:
            cur = m.group(1); fp[cur] = {}; continue
        m = re.match(r'\s+pad (\S+) x=(\S+) y=(\S+) sx=(\S+) sy=(\S+) hole=(\S+) slotlen=(\S+) holetype=\S+ holerot=\S+ layer=(\d+) plated=\S+ shape=(\d+)', ln)
        if m and cur:
            n, x, y, sx, sy, h, sl, lay, sh = m.groups()
            fp[cur][n] = dict(x=float(x), y=float(y), sx=float(sx), sy=float(sy), hole=float(h),
                              th=(lay == '74'), shape=int(sh), slot=float(sl))
    return fp

def load_compfp():
    d = {}
    for ln in open(os.path.join(HERE, 'log_pcb.txt'), encoding='utf-8', errors='replace'):
        m = re.match(r'comp (\S+) fp=(\S+) ', ln)
        if m: d[m.group(1)] = m.group(2)
    return d

def load_nets():
    d = {}
    for ln in open(os.path.join(BASE, 'evidence', 'G08_pcb_pad_nets_after_ECO.csv')):
        p = ln.strip().split(',')
        if len(p) == 3 and p[0] != 'Ref': d[(p[0], p[1])] = p[2]
    return d

FP, COMPFP, NETS = load_fp(), load_compfp(), load_nets()

# ---------------------------------------------------------------- placement
# ref: (x, y, rotation deg CCW)
PLACE = {
    'J1': (0.0, 35.0, 270),
    'R1': (11.2, 35.9, 0), 'R2': (11.2, 34.1, 0),
    'U2': (14.5, 44.0, 0), 'C1': (10.5, 42.9, 90), 'C2': (14.55, 47.2, 0),
    'U1': (37.0, 26.0, 0),
    'Y1': (24.5, 28.5, 180), 'C5': (26.5, 32.2, 90), 'C6': (23.95, 23.4, 0), 'R10': (28.6, 25.6, 270),
    'C14': (28.4, 22.6, 270), 'C15': (26.6, 22.6, 270),
    'C11': (30.25, 32.4, 90), 'C10': (33.5, 34.2, 0), 'R5': (35.25, 37.4, 90),
    'C7': (32.775, 16.6, 180), 'R8': (38.75, 17.3, 270), 'C12': (40.65, 17.2, 270), 'C8': (42.6, 17.6, 270),
    'C9': (44.4, 31.6, 90), 'C13': (46.25, 31.9, 90), 'C3': (44.5, 38.0, 0),
    'R6': (39.5, 43.0, 180), 'R7': (35.4, 43.0, 0), 'R9': (44.0, 10.6, 90),
    'J2': (63.0, 47.5, 0), 'J3': (63.0, 31.0, 0), 'J4': (63.0, 12.5, 0),
    'SW1': (12.5, 10.0, 0), 'C4': (16.2, 10.0, 270),
    'R3': (19.0, 11.0, 270), 'D1': (19.0, 8.0, 90),
    'R4': (23.0, 11.0, 270), 'D2': (23.0, 8.0, 90),
    'TP1': (29.0, 4.5, 0), 'TP2': (35.0, 4.5, 0), 'TP3': (41.0, 4.5, 0), 'TP4': (47.0, 4.5, 0),
}

def rot(px, py, r):
    a = math.radians(r)
    return px * math.cos(a) - py * math.sin(a), px * math.sin(a) + py * math.cos(a)

def pad(ref, pin):
    x0, y0, r = PLACE[ref]
    p = FP[COMPFP[ref]][pin]
    dx, dy = rot(p['x'], p['y'], r)
    sx, sy = (p['sy'], p['sx']) if r % 180 == 90 else (p['sx'], p['sy'])
    return dict(x=round(x0 + dx, 4), y=round(y0 + dy, 4), sx=sx, sy=sy, th=p['th'], shape=p['shape'],
                hole=p['hole'], slot=p['slot'], net=NETS.get((ref, pin), 'NC:%s.%s' % (ref, pin)), ref=ref, pin=pin)

def P(tok):
    """'U1.46' -> (x, y) of pad centre; tuples pass through."""
    if isinstance(tok, tuple): return tok
    ref, pin = tok.split('.', 1)
    q = pad(ref, pin)
    return (q['x'], q['y'])

# ---------------------------------------------------------------- routes
# (net, layer 'T'/'B', width, [points])  points: 'REF.PIN' or (x, y)
R, V = [], []
def tr(net, layer, w, *pts): R.append((net, layer, w, [P(p) for p in pts]))
def via(net, x, y): V.append((net, x, y))
G, D3 = 'GND', 'VDD_3V3'
W_PWR, W_PIN, W_SIG = 0.50, 0.30, 0.20

# --- USB-C input, CC, VBUS
tr(G, 'T', W_PWR, 'J1.B12', (6.48, 39.0))
tr(G, 'T', W_PWR, 'J1.A12', (6.48, 31.0))
tr('CC1', 'T', W_SIG, 'J1.A5', (9.6, 35.5), (10.0, 35.9), 'R1.1')
tr('CC2', 'T', W_SIG, 'J1.B5', (9.6, 34.5), (10.0, 34.1), 'R2.1')
tr(G, 'T', W_PWR, 'R1.2', (13.3, 35.9)); via(G, 13.3, 35.9)
tr(G, 'T', W_PWR, 'R2.2', (13.3, 34.1)); via(G, 13.3, 34.1)
VB = 'VBUS_5V'
tr(VB, 'T', W_PWR, 'J1.B9', (8.4, 36.52)); via(VB, 8.4, 36.52)
tr(VB, 'T', W_PWR, 'J1.A9', (8.4, 33.48)); via(VB, 8.4, 33.48)
tr(VB, 'B', W_PWR, (8.4, 36.52), (8.4, 33.48))
tr(VB, 'T', W_PWR, (8.4, 36.52), (8.4, 40.2), (9.6, 41.4), 'C1.1', (15.45, 41.4), 'U2.3')
tr(VB, 'T', W_PWR, (13.55, 41.4), 'U2.1')
tr(VB, 'T', W_PWR, (8.4, 33.48), (8.4, 6.0), (27.5, 6.0), 'TP1.1')
# --- regulator
tr(G, 'T', W_PWR, 'U2.2', (14.5, 44.0)); via(G, 14.5, 44.0)
tr(G, 'T', W_PWR, 'C1.2', (10.5, 45.9)); via(G, 10.5, 45.9)
tr(D3, 'T', W_PWR, 'U2.5', (13.55, 47.2)); tr(D3, 'T', W_PWR, 'C2.1', (12.2, 47.2)); via(D3, 12.2, 47.2)
tr(G, 'T', W_PWR, 'C2.2', (16.9, 47.2)); via(G, 16.9, 47.2)
# --- HSE crystal (kept on top, short, GND vias at both case pads)
tr('HSE_IN', 'T', W_SIG, 'Y1.1', 'C5.1')
tr('HSE_IN', 'T', W_SIG, 'Y1.1', (28.8, 29.7), (29.95, 28.55), (29.95, 27.75), 'U1.5')
tr(G, 'T', W_PWR, 'C5.2', (26.5, 34.3)); via(G, 26.5, 34.3)
tr('XTAL_OUT', 'T', W_SIG, 'Y1.3', (22.5, 24.775), 'R10.2')
tr('XTAL_OUT', 'T', W_SIG, 'C6.1', (23.125, 24.775))
tr(G, 'T', W_PWR, 'C6.2', (24.775, 22.0)); via(G, 24.775, 22.0)
tr('HSE_OUT', 'T', W_SIG, 'R10.1', (28.6, 27.25), 'U1.6')
tr(G, 'T', W_PWR, 'Y1.4', (26.5, 25.9)); via(G, 26.5, 25.9)
tr(G, 'T', W_PWR, 'Y1.2', (20.9, 29.7)); via(G, 20.9, 29.7)
# --- left side: NRST, VSSA, VDDA, VBAT
tr('NRST', 'T', W_SIG, 'U1.7', (30.4, 26.75), (29.95, 26.45)); via('NRST', 29.95, 26.45)
tr(G, 'T', W_PIN, 'U1.12', (30.3, 24.25), (29.95, 24.55)); via(G, 29.95, 24.55)
tr(D3, 'T', W_PIN, 'U1.13', (28.9, 23.75), 'C14.1')
tr(D3, 'T', W_PWR, 'C14.1', (26.6, 23.425))
tr(D3, 'T', W_PWR, 'C14.1', (29.4, 22.425)); via(D3, 29.4, 22.425)
tr(G, 'T', W_PWR, 'C14.2', (28.4, 20.5)); via(G, 28.4, 20.5)
tr(G, 'T', W_PWR, 'C15.2', (26.6, 20.3)); via(G, 26.6, 20.3)
tr(D3, 'T', W_PIN, 'U1.1', (30.25, 29.75), 'C11.1')
tr(D3, 'T', W_PWR, 'C11.1', (31.6, 31.575)); via(D3, 31.6, 31.575)
tr(G, 'T', W_PWR, 'C11.2', (30.25, 34.5)); via(G, 30.25, 34.5)
# --- top row: VDD64/VSS63, BOOT0, I2C, SWCLK
tr(D3, 'T', W_PIN, 'U1.64', (33.25, 33.625), 'C10.1')
tr(G, 'T', W_PIN, 'U1.63', (33.75, 33.625), 'C10.2')
tr(D3, 'T', W_PWR, 'C10.1', (31.4, 34.2)); via(D3, 31.4, 34.2)
tr(G, 'T', W_PWR, 'C10.2', (34.325, 35.5)); via(G, 34.325, 35.5)
tr('BOOT0', 'T', W_SIG, 'U1.60', 'R5.1')
tr(G, 'T', W_PWR, 'R5.2', (35.25, 39.5)); via(G, 35.25, 39.5)
SDA, SCL = 'I2C1_SDA', 'I2C1_SCL'
tr(SDA, 'T', W_SIG, 'U1.59', (35.75, 33.0), (37.25, 34.5), (37.25, 50.0), (69.6, 50.0), (69.6, 9.96), 'J4.2')
tr(SCL, 'T', W_SIG, 'U1.58', (36.25, 32.9), (37.85, 34.5), (37.85, 49.4), (69.0, 49.4), (69.0, 12.5), 'J4.1')
tr(SCL, 'T', W_SIG, (37.85, 43.0), 'R6.2')
tr(D3, 'T', W_PWR, 'R6.1', (41.6, 43.0)); via(D3, 41.6, 43.0)
tr(SDA, 'T', W_SIG, (37.25, 43.0), 'R7.2')
tr(D3, 'T', W_PWR, 'R7.1', (33.3, 43.0)); via(D3, 33.3, 43.0)
tr('SWCLK', 'T', W_SIG, 'U1.49', (40.75, 33.4)); via('SWCLK', 40.75, 33.4)
tr('SWCLK', 'B', W_SIG, (40.75, 33.4), (40.75, 44.96), 'J2.2')
# --- right side: SWDIO, VCAP2, VDD48, bulk
tr('SWDIO', 'T', W_SIG, 'U1.46', (47.6, 28.75), (47.6, 47.5), 'J2.1')
tr('VCAP2', 'T', W_SIG, 'U1.47', (45.4, 29.25), (46.25, 30.1), 'C13.1')
tr(G, 'T', W_PWR, 'C13.2', (46.25, 34.2)); via(G, 46.25, 34.2)
tr(D3, 'T', W_PIN, 'U1.48', (44.4, 29.75), 'C9.1')
tr(D3, 'T', W_PWR, 'C9.1', (43.1, 30.775)); via(D3, 43.1, 30.775)
tr(G, 'T', W_PWR, 'C9.2', (44.4, 33.7)); via(G, 44.4, 33.7)
tr(D3, 'T', W_PWR, 'C3.1', (43.0, 39.9)); via(D3, 43.0, 39.9)
tr(G, 'T', W_PWR, 'C3.2', (46.0, 39.9)); via(G, 46.0, 39.9)
# --- bottom row: VSS18, VDD19, SPI, STAT, BOOT1, VCAP1, VDD32
tr(G, 'T', W_PIN, 'U1.18', (33.75, 19.3), (33.2, 18.75), (32.9, 18.45)); via(G, 32.9, 18.45)
tr(D3, 'T', W_PIN, 'U1.19', (34.25, 18.6), (33.6, 17.95), (33.6, 17.6)); via(D3, 33.6, 17.6)
tr(D3, 'T', W_PWR, (33.6, 17.6), 'C7.1')
tr(G, 'T', W_PWR, 'C7.2', (31.95, 15.3)); via(G, 31.95, 15.3)
SPI = [('SPI1_CS_N', 'U1.20', 12.2, 66.8, 'J3.1'), ('SPI1_SCK', 'U1.21', 12.8, 66.2, 'J3.2'),
       ('SPI1_MISO', 'U1.22', 13.4, 65.6, 'J3.3'), ('SPI1_MOSI', 'U1.23', 14.0, 65.0, 'J3.4')]
for net, pin, ylow, xcor, hdr in SPI:
    x0 = P(pin)[0]; yh = P(hdr)[1]
    tr(net, 'T', W_SIG, pin, (x0, ylow), (46.0, ylow), (48.4, ylow + 2.4), (xcor, ylow + 2.4), (xcor, yh), hdr)
tr('SPI1_CS_N', 'T', W_SIG, (44.0, 12.2), 'R9.2')
tr(D3, 'T', W_PWR, 'R9.1', (44.0, 8.4)); via(D3, 44.0, 8.4)
tr('STAT', 'T', W_SIG, 'U1.26', (37.75, 18.6)); via('STAT', 37.75, 18.6)
tr('STAT', 'B', W_SIG, (37.75, 18.6), (35.75, 16.6), (25.6, 16.6), (23.0, 14.0), (23.0, 13.2)); via('STAT', 23.0, 13.2)
tr('STAT', 'T', W_SIG, (23.0, 13.2), 'R4.1')
tr('BOOT1', 'T', W_SIG, 'U1.28', 'R8.1')
tr(G, 'T', W_PWR, 'R8.2', (38.75, 15.2)); via(G, 38.75, 15.2)
tr('VCAP1', 'T', W_SIG, 'U1.31', (40.25, 18.5))
tr(G, 'T', W_PWR, 'C12.2', (40.65, 15.0)); via(G, 40.65, 15.0)
tr(D3, 'T', W_PIN, 'U1.32', (40.75, 19.6), (41.4, 19.6), (42.6, 18.4))
tr(D3, 'T', W_PWR, 'C8.1', (43.9, 18.425)); via(D3, 43.9, 18.425)
tr(G, 'T', W_PWR, 'C8.2', (42.6, 15.5)); via(G, 42.6, 15.5)
# --- NRST network (bottom): MCU -> SW1/C4 (lower left), TP4 (bottom), J2.3 (SWD)
tr('NRST', 'B', W_SIG, (29.95, 26.45), (28.7, 25.2), (17.6, 25.2), (14.2, 21.8), (14.2, 11.8)); via('NRST', 14.2, 11.8)  # y=25.2: clear of Y1 body (y>=26.9) on every layer
tr('NRST', 'T', W_SIG, (14.2, 11.8), 'SW1.1')
tr('NRST', 'T', W_SIG, (14.2, 10.825), 'C4.1')
tr('NRST', 'B', W_SIG, (29.95, 26.45), (47.0, 26.45), (47.0, 42.42), 'J2.3')
tr('NRST', 'B', W_SIG, (47.0, 26.45), (47.0, 6.3)); via('NRST', 47.0, 6.3)
tr('NRST', 'T', W_SIG, (47.0, 6.3), 'TP4.1')
tr(G, 'T', W_PWR, 'SW1.2', (10.8, 11.8)); via(G, 10.8, 11.8)
tr(G, 'T', W_PWR, 'C4.2', (16.2, 7.9)); via(G, 16.2, 7.9)
# --- LEDs
tr('PWR_A', 'T', W_SIG, 'R3.2', 'D1.2')
tr(D3, 'T', W_PWR, 'R3.1', (19.0, 13.1)); via(D3, 19.0, 13.1)
tr(G, 'T', W_PWR, 'D1.1', (20.2, 7.25)); via(G, 20.2, 7.25)
tr('STAT_A', 'T', W_SIG, 'R4.2', 'D2.2')
tr(G, 'T', W_PWR, 'D2.1', (24.2, 7.25)); via(G, 24.2, 7.25)
# --- test points
tr(D3, 'T', W_PWR, 'TP2.1', (35.0, 6.3)); via(D3, 35.0, 6.3)
tr(G, 'T', W_PWR, 'TP3.1', (41.0, 6.3)); via(G, 41.0, 6.3)

# ---------------------------------------------------------------- geometry
def seg_dist(a, b, c, d):
    """min distance between segments ab and cd"""
    def dot(u, v): return u[0]*v[0] + u[1]*v[1]
    def sub(u, v): return (u[0]-v[0], u[1]-v[1])
    def pt_seg(p, a, b):
        ab = sub(b, a); t = 0.0
        L2 = dot(ab, ab)
        if L2 > 0: t = max(0.0, min(1.0, dot(sub(p, a), ab) / L2))
        q = (a[0] + t*ab[0], a[1] + t*ab[1])
        return math.hypot(p[0]-q[0], p[1]-q[1])
    def cross(o, a, b): return (a[0]-o[0])*(b[1]-o[1]) - (a[1]-o[1])*(b[0]-o[0])
    d1, d2, d3, d4 = cross(c, d, a), cross(c, d, b), cross(a, b, c), cross(a, b, d)
    if ((d1 > 0) != (d2 > 0)) and ((d3 > 0) != (d4 > 0)) and d1*d2 < 0 and d3*d4 < 0: return 0.0
    return min(pt_seg(a, c, d), pt_seg(b, c, d), pt_seg(c, a, b), pt_seg(d, a, b))

class Shape:
    """capsule (segment + radius) or rectangle (axis aligned, optional corner radius ignored)"""
    def __init__(self, kind, net, layers, **k):
        self.kind, self.net, self.layers = kind, net, layers
        self.__dict__.update(k)
    def edges(self):
        x0, x1, y0, y1 = self.x0, self.x1, self.y0, self.y1
        return [((x0, y0), (x1, y0)), ((x1, y0), (x1, y1)), ((x1, y1), (x0, y1)), ((x0, y1), (x0, y0))]
    def inside(self, p):
        return self.x0 <= p[0] <= self.x1 and self.y0 <= p[1] <= self.y1

def dist(a, b):
    if a.kind == 'cap' and b.kind == 'cap':
        return seg_dist(a.p, a.q, b.p, b.q) - a.r - b.r
    if a.kind == 'rect' and b.kind == 'cap': a, b = b, a
    if a.kind == 'cap' and b.kind == 'rect':
        if b.inside(a.p) or b.inside(a.q): return -1.0
        return min(seg_dist(a.p, a.q, e0, e1) for e0, e1 in b.edges()) - a.r
    # rect-rect
    dx = max(0.0, max(a.x0, b.x0) - min(a.x1, b.x1))
    dy = max(0.0, max(a.y0, b.y0) - min(a.y1, b.y1))
    return math.hypot(dx, dy) if (dx > 0 or dy > 0) else -1.0

def pad_shapes():
    out = []
    for ref in PLACE:
        for pin in FP[COMPFP[ref]]:
            q = pad(ref, pin)
            layers = {'T', 'B'} if q['th'] else {'T'}
            if q['shape'] == 1 and abs(q['sx'] - q['sy']) < 1e-6:
                out.append(Shape('cap', q['net'], layers, p=(q['x'], q['y']), q=(q['x'], q['y']), r=q['sx']/2, tag='%s.%s' % (ref, pin), pad=q))
            elif q['shape'] == 1:   # obround (USB shell slots)
                if q['sx'] > q['sy']:
                    h = (q['sx'] - q['sy']) / 2; s = Shape('cap', q['net'], layers, p=(q['x']-h, q['y']), q=(q['x']+h, q['y']), r=q['sy']/2)
                else:
                    h = (q['sy'] - q['sx']) / 2; s = Shape('cap', q['net'], layers, p=(q['x'], q['y']-h), q=(q['x'], q['y']+h), r=q['sx']/2)
                s.tag, s.pad = '%s.%s' % (ref, pin), q; out.append(s)
            else:
                out.append(Shape('rect', q['net'], layers, x0=q['x']-q['sx']/2, x1=q['x']+q['sx']/2,
                                 y0=q['y']-q['sy']/2, y1=q['y']+q['sy']/2, tag='%s.%s' % (ref, pin), pad=q))
    return out

def route_shapes():
    out = []
    for i, (net, lay, w, pts) in enumerate(R):
        for j in range(len(pts) - 1):
            out.append(Shape('cap', net, {lay}, p=pts[j], q=pts[j+1], r=w/2, tag='route%d.%d %s' % (i, j, net), w=w))
    for i, (net, x, y) in enumerate(V):
        out.append(Shape('cap', net, {'T', 'B'}, p=(x, y), q=(x, y), r=VIA_D/2, tag='via%d %s (%.2f,%.2f)' % (i, net, x, y), via=True))
    return out

def silk_shapes():
    """footprint silk (from Altium readback, footprint-relative) placed per PLACE; capsules on 'TO'."""
    out = []
    fn = os.path.join(HERE, 'silk_rel.csv')
    if not os.path.exists(fn): return out
    rel = defaultdict(list)
    for ln in open(fn):
        p = ln.strip().split(',')
        rel[p[0]].append(p[1:])
    for ref, (x0, y0, r) in PLACE.items():
        for it in rel.get(COMPFP[ref], []):
            kind, lay = it[0], it[1]
            if kind == 'track':
                a = rot(float(it[2]), float(it[3]), r); b = rot(float(it[4]), float(it[5]), r)
                out.append(Shape('cap', ref, {lay}, p=(x0 + a[0], y0 + a[1]), q=(x0 + b[0], y0 + b[1]), r=float(it[6]) / 2, tag='silk ' + ref))
            else:
                c = rot(float(it[2]), float(it[3]), r); rad = float(it[4]); w = float(it[5])
                cx, cy = x0 + c[0], y0 + c[1]
                pts = [(cx + rad * math.cos(math.radians(k * 15)), cy + rad * math.sin(math.radians(k * 15))) for k in range(25)]
                for pa, pb in zip(pts, pts[1:]):
                    out.append(Shape('cap', ref, {lay}, p=pa, q=pb, r=w / 2, tag='silk arc ' + ref))
    return out

def silk_check(pads, min_gap=0.15, mask_exp=0.05):
    errs = []
    for s in silk_shapes():
        if 'TO' not in s.layers: continue
        for m in pads:
            if 'T' not in m.layers or m.pad['ref'] == s.net: continue
            d = dist(s, m) - mask_exp
            if d < min_gap - 1e-6:
                errs.append('SILK  %s -> mask %s : %.3f' % (s.tag, m.tag, d))
    return sorted(set(errs))

def check():
    pads, routes = pad_shapes(), route_shapes()
    allc = pads + routes
    errs = []
    # clearance between different nets on a shared layer
    for i in range(len(allc)):
        a = allc[i]
        for j in range(i + 1, len(allc)):
            b = allc[j]
            if a.net == b.net or not (a.layers & b.layers): continue
            if getattr(a, 'pad', None) and getattr(b, 'pad', None) and a.pad['ref'] == b.pad['ref']: continue
            d = dist(a, b)
            if d < CLR - 1e-6:
                errs.append('CLEARANCE %.3f  %s  <->  %s' % (d, a.tag, b.tag))
    # board edge and mounting holes
    for s in allc:
        pts = [s.p, s.q] if s.kind == 'cap' else [(s.x0, s.y0), (s.x1, s.y1)]
        rr = s.r if s.kind == 'cap' else 0.0
        for (x, y) in pts:
            if min(x - rr, y - rr, BOARD_W - x - rr, BOARD_H - y - rr) < EDGE - 1e-6:
                errs.append('EDGE  %s at (%.2f, %.2f)' % (s.tag, x, y))
        for hx, hy in HOLES:
            hole = Shape('cap', 'HOLE', {'T', 'B'}, p=(hx, hy), q=(hx, hy), r=1.6)
            if dist(s, hole) < 0.30: errs.append('HOLE  %s near (%.1f, %.1f)' % (s.tag, hx, hy))
    # connectivity: union-find over touching same-net copper; plane nets joined through TH pads and vias
    parent = list(range(len(allc) + 2))
    def f(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]; i = parent[i]
        return i
    def u(i, j): parent[f(i)] = f(j)
    PLANE = {'GND': len(allc), 'VDD_3V3': len(allc) + 1}
    for i, s in enumerate(allc):
        if s.net in PLANE and ('T' in s.layers and 'B' in s.layers):
            u(i, PLANE[s.net])
    bynet = defaultdict(list)
    for i, s in enumerate(allc): bynet[s.net].append(i)
    for net, idx in bynet.items():
        for a in range(len(idx)):
            for b in range(a + 1, len(idx)):
                A, B = allc[idx[a]], allc[idx[b]]
                if not (A.layers & B.layers): continue
                if dist(A, B) <= 1e-6: u(idx[a], idx[b])
    for net, idx in sorted(bynet.items()):
        if net.startswith('NC:'): continue
        padidx = [i for i in idx if getattr(allc[i], 'pad', None)]
        groups = defaultdict(list)
        for i in padidx: groups[f(i)].append(allc[i].tag)
        if len(groups) > 1:
            errs.append('OPEN  %s: %s' % (net, ' | '.join(','.join(g) for g in groups.values())))
    errs += silk_check(pads)
    return errs

# ---------------------------------------------------------------- DelphiScript writers
def write_place():
    L = ['{ generated by layout.py: component placement }', 'procedure PlaceAll;', 'var C : IPCB_Component; N : Integer;', 'begin',
         "  StartLog('PlaceAll');", '  if not OpenBoard then exit;', '  N := 0;', '  PCBServer.PreProcess;', '  try']
    for ref, (x, y, r) in PLACE.items():
        L.append("    C := Board.GetPcbComponentByRefDes('%s');" % ref)
        L.append("    if C = nil then L('ERROR missing %s') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := %d; C.MoveToXY(OX + MM(%.4f), OY + MM(%.4f)); C.EndModify; Inc(N); end;" % (ref, r, x, y))
    L += ['  finally', '    PCBServer.PostProcess;', '  end;', "  L('placed ' + IntToStr(N));", '  SaveBoard;', 'end;', '']
    return '\n'.join(L)

def write_route():
    L = ['{ generated by layout.py: tracks and vias (hand-planned 45-degree routing) }',
         'function NetObj(Nm : String) : IPCB_Net;',
         'var It : IPCB_BoardIterator; N : IPCB_Net;', 'begin', '  Result := nil;',
         '  It := Board.BoardIterator_Create;', '  It.AddFilter_ObjectSet(MkSet(eNetObject));', '  It.AddFilter_LayerSet(AllLayers);',
         '  It.AddFilter_Method(eProcessAll);', '  N := It.FirstPCBObject;', '  while N <> nil do', '  begin',
         '    if N.Name = Nm then Result := N;', '    N := It.NextPCBObject;', '  end;', '  Board.BoardIterator_Destroy(It);',
         "  if Result = nil then L('ERROR no net ' + Nm);", 'end;', '',
         'procedure Tk(Net : String; Lay : Integer; W, X1, Y1, X2, Y2 : Double);', 'var T : IPCB_Track; Nn : IPCB_Net;', 'begin',
         '  T := PCBServer.PCBObjectFactory(eTrackObject, eNoDimension, eCreate_Default);',
         '  T.X1 := OX + MM(X1); T.Y1 := OY + MM(Y1); T.X2 := OX + MM(X2); T.Y2 := OY + MM(Y2);',
         '  T.Layer := Lay; T.Width := MM(W);', '  Nn := NetObj(Net);', '  T.Net := Nn;', '  Board.AddPCBObject(T);',
         '  if Nn <> nil then Nn.AddPCBObject(T);',
         '  PCBServer.SendMessageToRobots(Board.I_ObjectAddress, c_Broadcast, PCBM_BoardRegisteration, T.I_ObjectAddress);', 'end;', '',
         'procedure Vi(Net : String; X, Y : Double);', 'var Vv : IPCB_Via; Nn : IPCB_Net;', 'begin',
         '  Vv := PCBServer.PCBObjectFactory(eViaObject, eNoDimension, eCreate_Default);',
         '  Vv.X := OX + MM(X); Vv.Y := OY + MM(Y); Vv.Size := MM(%.2f); Vv.HoleSize := MM(%.2f);' % (VIA_D, VIA_H),
         '  Vv.LowLayer := eBottomLayer; Vv.HighLayer := eTopLayer; Vv.IsTenting_Top := True; Vv.IsTenting_Bottom := True;', '  Nn := NetObj(Net);', '  Vv.Net := Nn;', '  Board.AddPCBObject(Vv);',
         '  if Nn <> nil then Nn.AddPCBObject(Vv);',
         '  PCBServer.SendMessageToRobots(Board.I_ObjectAddress, c_Broadcast, PCBM_BoardRegisteration, Vv.I_ObjectAddress);', 'end;', '',
         '{ remove all free tracks and vias on copper (re-runnable) }',
         'procedure ClearCopper;', 'var It : IPCB_BoardIterator; O : IPCB_Primitive; Lst : TInterfaceList; I : Integer;', 'begin',
         '  Lst := TInterfaceList.Create;', '  It := Board.BoardIterator_Create;', '  It.AddFilter_ObjectSet(MkSet(eTrackObject, eViaObject, eArcObject));',
         '  It.AddFilter_LayerSet(MkSet(eTopLayer, eBottomLayer, eMultiLayer));', '  It.AddFilter_Method(eProcessAll);', '  O := It.FirstPCBObject;',
         '  while O <> nil do begin if not O.InComponent then Lst.Add(O); O := It.NextPCBObject; end;', '  Board.BoardIterator_Destroy(It);',
         '  for I := 0 to Lst.Count - 1 do Board.RemovePCBObject(Lst.Items[I]);', "  L('cleared copper objects ' + IntToStr(Lst.Count));", 'end;', '',
         'procedure RouteAll;', 'begin', "  StartLog('RouteAll');", '  if not OpenBoard then exit;', '  PCBServer.PreProcess;', '  try', '    ClearCopper;']
    nt = 0
    for net, lay, w, pts in R:
        ly = 'eTopLayer' if lay == 'T' else 'eBottomLayer'
        for j in range(len(pts) - 1):
            (x1, y1), (x2, y2) = pts[j], pts[j+1]
            if abs(x1-x2) < 1e-9 and abs(y1-y2) < 1e-9: continue
            L.append("    Tk('%s', %s, %.2f, %.4f, %.4f, %.4f, %.4f);" % (net, ly, w, x1, y1, x2, y2)); nt += 1
    for net, x, y in V:
        L.append("    Vi('%s', %.4f, %.4f);" % (net, x, y))
    L += ['  finally', '    PCBServer.PostProcess;', '  end;', "  L('tracks %d vias %d');" % (nt, len(V)), '  SaveBoard;', 'end;', '']
    return '\n'.join(L)

def angles_ok():
    bad = []
    for net, lay, w, pts in R:
        for j in range(len(pts) - 1):
            (x1, y1), (x2, y2) = pts[j], pts[j+1]
            dx, dy = abs(x2-x1), abs(y2-y1)
            if dx < 1e-6 or dy < 1e-6 or abs(dx-dy) < 0.02: continue
            if math.hypot(dx, dy) < 0.75: continue       # short pad-entry jogs
            bad.append('ANGLE %s %s (%.2f,%.2f)->(%.2f,%.2f)' % (net, lay, x1, y1, x2, y2))
    return bad

if __name__ == '__main__':
    if '--selftest' in sys.argv:
        tr('SPI1_SCK', 'T', W_SIG, (34.0, 25.0), (40.0, 25.0))      # crosses nothing? lies under U1: must hit pads
        del R[[i for i, r in enumerate(R) if r[0] == 'BOOT0'][0]]  # opens BOOT0
        tr('SWDIO', 'T', W_SIG, (47.6, 40.0), (44.0, 38.0))        # touches C3.1 (VDD) -> clearance
    errs = check()
    ang = angles_ok()
    for e in errs: print(e)
    for a in ang: print(a)
    print('placed=%d routes=%d segments=%d vias=%d errors=%d angle_notes=%d' % (
        len(PLACE), len(R), sum(len(p)-1 for _, _, _, p in R), len(V), len(errs), len(ang)))
    if '--write' in sys.argv:
        open(os.path.join(HERE, 'Place.pas'), 'w').write(write_place())
        open(os.path.join(HERE, 'Route.pas'), 'w').write(write_route())
        print('wrote Place.pas, Route.pas')
