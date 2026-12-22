"""Silkscreen planner for STM32F405 Rev A.

Inputs : layout.py (pads, placement), silk_dump.csv (footprint silk + text boxes read back from Altium).
Output : Silk.pas (designator positions + free labels + header pin-1 dots), silk_plan.txt (report).
Rules  : silk -> pad mask opening >= SM_CLR, silk -> silk >= SS_CLR, silk -> board edge >= EDGE_CLR,
         silk -> NPTH hole edge >= HOLE_CLR.  Mask opening = pad + 0.05 mm (SolderMaskExpansion rule).
"""
import csv, math, os, sys
import layout as LY

HERE = os.path.dirname(os.path.abspath(__file__))
SM_CLR, SS_CLR, EDGE_CLR, HOLE_CLR = 0.15, 0.15, 0.30, 0.30
MASK_EXP = 0.05
STROKE = 0.15
H_DES = 0.8

Shape, dist = LY.Shape, LY.dist

# ---------------------------------------------------------------- read-back silk
FP_SILK, TEXTBOX, FREE_W = LY.silk_shapes(), {}, {}
for r in csv.reader(open(os.path.join(HERE, 'silk_dump.csv'))):
    if r[0] == 'text' and r[1].endswith('#name'):
        l, b, rr, t = map(float, r[3:7])
        TEXTBOX[r[1][:-5]] = (rr - l, t - b)
    elif r[0] == 'text' and r[1] == 'free':
        l, b, rr, t = map(float, r[3:7])
        FREE_W[r[7]] = (rr - l, t - b)

def est_w(text, h, ttf=False):
    if text in FREE_W: return FREE_W[text]
    if ttf: return (0.62 * h * len(text) + 0.2, h * 1.25)
    return (0.667 * (h / 0.8) * len(text) + 2 * STROKE, h + 2 * STROKE)

# ---------------------------------------------------------------- obstacles
MASK = []
for s in LY.pad_shapes():
    if s.kind == 'rect':
        m = Shape('rect', s.net, s.layers, x0=s.x0 - MASK_EXP, x1=s.x1 + MASK_EXP, y0=s.y0 - MASK_EXP, y1=s.y1 + MASK_EXP)
    else:
        m = Shape('cap', s.net, s.layers, p=s.p, q=s.q, r=s.r + MASK_EXP)
    m.tag = 'mask ' + s.tag; m.ref = s.pad['ref']
    MASK.append(m)
HOLES = [Shape('cap', 'H', {'T', 'B'}, p=h, q=h, r=1.6, tag='NPTH') for h in LY.HOLES]

def body(ref):
    xs, ys = [], []
    for m in MASK:
        if m.ref != ref: continue
        if m.kind == 'rect': xs += [m.x0, m.x1]; ys += [m.y0, m.y1]
        else: xs += [m.p[0] - m.r, m.q[0] + m.r]; ys += [m.p[1] - m.r, m.q[1] + m.r]
    for s in FP_SILK:
        if s.net == ref: xs += [s.p[0], s.q[0]]; ys += [s.p[1], s.q[1]]
    return min(xs), min(ys), max(xs), max(ys)

BODY = {ref: body(ref) for ref in LY.PLACE}

def rect_pt(b, x, y):
    dx = max(b[0] - x, 0, x - b[2]); dy = max(b[1] - y, 0, y - b[3])
    return math.hypot(dx, dy)

PLACED = []          # Shape rects of placed text (layer tagged)

def box_ok(bx, layer):
    x0, y0, x1, y1 = bx
    if x0 < EDGE_CLR or y0 < EDGE_CLR or x1 > LY.BOARD_W - EDGE_CLR or y1 > LY.BOARD_H - EDGE_CLR: return False
    R = Shape('rect', 'T', {layer}, x0=x0, x1=x1, y0=y0, y1=y1)
    side = 'T' if layer == 'TO' else 'B'
    for h in HOLES:
        if dist(R, h) < HOLE_CLR: return False
    for m in MASK:
        if side in m.layers and dist(R, m) < SM_CLR: return False
    for s in FP_SILK:
        if layer in s.layers and dist(R, s) < SS_CLR: return False
    for p in PLACED:
        if layer in p.layers and dist(R, p) < SS_CLR: return False
    return True

def search(owner, w, h, ax, ay, prefer, layer='TO', radius=7.0, step=0.1, body_ref=None):
    """box of size w x h (box includes stroke padding); returns (x0,y0) of the box or None."""
    b = BODY.get(body_ref) if body_ref else (ax, ay, ax, ay)
    cands = []
    n = int(radius / step)
    for i in range(-n, n + 1):
        for j in range(-n, n + 1):
            cx, cy = ax + i * step, ay + j * step
            x0, y0 = cx - w / 2, cy - h / 2
            d = rect_pt(b, cx, cy)
            # direction bias: prefer[0] in 'up','down','left','right','any'
            bias = 0.0
            if prefer == 'up' and cy < b[3]: bias = 1.0
            if prefer == 'down' and cy > b[1]: bias = 1.0
            if prefer == 'left' and cx > b[0]: bias = 1.0
            if prefer == 'right' and cx < b[2]: bias = 1.0
            amb = 0.0
            if body_ref:
                for ref, ob in BODY.items():
                    if ref != body_ref and rect_pt(ob, cx, cy) + 0.3 < d: amb = 2.0; break
            cands.append((d + bias + amb + 0.01 * (abs(i) + abs(j)) * step, x0, y0))
    cands.sort()
    for c, x0, y0 in cands:
        if box_ok((x0, y0, x0 + w, y0 + h), layer):
            return x0, y0, c
    return None

# ---------------------------------------------------------------- labels
PIN1 = []   # header pin-1 dots (x, y)
FREE = []   # (text, x_loc, y_loc, h, layer, ttf, mirror)
for ref in ('J2', 'J3', 'J4'):
    x, y = LY.P(ref + '.1')
    PIN1.append((x + 1.80, y))
for (x, y) in PIN1:
    for k in range(13):
        a, b2 = math.radians(k * 30), math.radians((k + 1) * 30)
        FP_SILK.append(Shape('cap', 'pin1', {'TO'}, p=(x + 0.15 * math.cos(a), y + 0.15 * math.sin(a)), q=(x + 0.15 * math.cos(b2), y + 0.15 * math.sin(b2)), r=0.125, tag='pin1 dot'))

HDR = {'J2': ['SWDIO', 'SWCLK', 'NRST', '3V3', 'GND'], 'J3': ['CS', 'SCK', 'MISO', 'MOSI', '3V3', 'GND'], 'J4': ['SCL', 'SDA', '3V3', 'GND']}
report, fails = [], []

def place_fixed(text, x0, y0, w, h, layer='TO', ttf=False, mirror=False, tag='', th=H_DES):
    ok = box_ok((x0, y0, x0 + w, y0 + h), layer)
    PLACED.append(Shape('rect', 'T', {layer}, x0=x0, x1=x0 + w, y0=y0, y1=y0 + h))
    pad = 0.1 if ttf else STROKE
    FREE.append((text, x0 + pad, y0 + pad, th, layer, ttf, mirror))
    report.append('%-6s %-22s box (%.2f,%.2f)-(%.2f,%.2f) %s' % ('FIXED', text, x0, y0, x0 + w, y0 + h, 'ok' if ok else 'CONFLICT'))
    if not ok: fails.append(text)

# header pin labels: right-aligned 0.20 mm left of the pad mask opening
for ref, names in HDR.items():
    for i, nm in enumerate(names):
        x, y = LY.P('%s.%d' % (ref, i + 1))
        w, h = est_w(nm, H_DES)
        xr = x - 1.90
        place_fixed(nm, xr - w, y - h / 2 + 0.0, w, h)

def place_search(text, ax, ay, prefer, h=H_DES, layer='TO', ttf=False, mirror=False, body_ref=None, radius=7.0):
    w, hh = est_w(text, h, ttf)
    r = search(text, w, hh, ax, ay, prefer, layer, radius, body_ref=body_ref)
    if r is None:
        fails.append(text); report.append('FAIL   %s' % text); return None
    x0, y0, c = r
    PLACED.append(Shape('rect', 'T', {layer}, x0=x0, x1=x0 + w, y0=y0, y1=y0 + hh))
    pad = 0.1 if ttf else STROKE
    report.append('%-6s %-22s box (%.2f,%.2f)-(%.2f,%.2f) cost %.2f' % ('SEARCH', text, x0, y0, x0 + w, y0 + hh, c))
    return (x0 + pad, y0 + pad)

# functional labels first (they have the tightest wanted positions)
for tp, nm in (('TP1', '5V'), ('TP2', '3V3'), ('TP3', 'GND'), ('TP4', 'NRST')):
    x, y = LY.P(tp + '.1')
    r = place_search(nm, x, y - 2.0, 'down', radius=2.5)
    if r: FREE.append((nm, r[0], r[1], H_DES, 'TO', False, False))
HDES = {}
FUNC = [('RST', 'SW1', 'down'), ('PWR', 'D1', 'down'), ('STAT', 'D2', 'down'), ('5V IN', 'J1', 'right'),
        ('SWD', 'J2', 'up'), ('SPI', 'J3', 'up'), ('I2C', 'J4', 'up')]
for nm, ref, pref in FUNC:
    b = BODY[ref]
    ax, ay = ((b[0] + b[2]) / 2, b[1] - 0.8) if pref == 'down' else ((b[0] + b[2]) / 2, b[3] + 0.8) if pref == 'up' else (b[2] + 2.0, (b[1] + b[3]) / 2)
    if ref == 'J1': ax, ay = 3.6, 41.3
    r = place_search(nm, ax, ay, pref, body_ref=None, radius=3.0)
    if r:
        FREE.append((nm, r[0], r[1], H_DES, 'TO', False, False))
        if ref in ('J2', 'J3', 'J4'):     # designator just left of the function label
            w, h = TEXTBOX[ref]; lx0 = r[0] - STROKE; ly0 = r[1] - STROKE
            x0 = lx0 - 0.30 - w
            ok = box_ok((x0, ly0, x0 + w, ly0 + h), 'TO')
            PLACED.append(Shape('rect', 'T', {'TO'}, x0=x0, x1=x0 + w, y0=ly0, y1=ly0 + h))
            HDES[ref] = (x0 + STROKE, ly0 + STROKE)
            report.append('DESFIX %-22s box (%.2f,%.2f)-(%.2f,%.2f) %s' % (ref, x0, ly0, x0 + w, ly0 + h, 'ok' if ok else 'CONFLICT'))
            if not ok: fails.append(ref)
r = place_search('STM32F405 \u2022 Rev A', 27.0, 48.6, 'any', h=1.2, ttf=True, radius=4.0)
if r: FREE.append(('STM32F405 \u2022 Rev A', r[0], r[1], 1.2, 'TO', True, False))
for txt, ay in (('Niketh Nallamolu', 41.0), ('STM32F405 Control Board  Rev A', 39.2)):
    r = place_search(txt, 27.0, ay, 'any', h=1.0, layer='BO', ttf=True, radius=4.0)
    if r: FREE.append((txt, r[0], r[1], 1.0, 'BO', True, True))

# designators, tightest first
ORDER = ['C10', 'C11', 'R5', 'C5', 'R10', 'C14', 'C15', 'C6', 'C7', 'R8', 'C12', 'C8', 'C9', 'C13', 'C3', 'Y1', 'U1',
         'R6', 'R7', 'R9', 'C1', 'C2', 'U2', 'R1', 'R2', 'J1', 'SW1', 'C4', 'R3', 'R4', 'D1', 'D2',
         'TP1', 'TP2', 'TP3', 'TP4', 'J2', 'J3', 'J4']
assert sorted(ORDER) == sorted(LY.PLACE), set(LY.PLACE) ^ set(ORDER)
DES = {}
for ref in ORDER:
    if ref in HDES:
        DES[ref] = HDES[ref]; continue
    w, h = TEXTBOX[ref]
    b = BODY[ref]
    pref = 'up' if ref in ('J2', 'J3', 'J4') else 'any'
    r = search(ref, w, h, (b[0] + b[2]) / 2, (b[1] + b[3]) / 2, pref, 'TO', 6.0, body_ref=ref)
    if r is None:
        fails.append(ref); report.append('FAIL   designator %s' % ref); continue
    x0, y0, c = r
    PLACED.append(Shape('rect', 'T', {'TO'}, x0=x0, x1=x0 + w, y0=y0, y1=y0 + h))
    DES[ref] = (x0 + STROKE, y0 + STROKE)
    report.append('DES    %-22s box (%.2f,%.2f)-(%.2f,%.2f) cost %.2f' % (ref, x0, y0, x0 + w, y0 + h, c))

# ---------------------------------------------------------------- footprint silk self-check (other parts' pads)
fp_issues = []
for s in FP_SILK:
    if s.net == 'pin1': continue
    for m in MASK:
        if 'T' in m.layers and m.ref != s.net:
            d = dist(s, m)
            if d < SM_CLR: fp_issues.append('%s near %s: %.3f' % (s.tag, m.tag, d))

def pas_str(t):
    return "'" + t.replace("'", "''").replace('\u2022', "'#8226'") + "'"

def write_pas():
    L = ['{ generated by silk.py }',
         'procedure ClearFreeSilk;', 'var It : IPCB_BoardIterator; O : IPCB_Primitive; Lst : TInterfaceList; I : Integer;', 'begin',
         '  Lst := TInterfaceList.Create;', '  It := Board.BoardIterator_Create;', '  It.AddFilter_ObjectSet(MkSet(eTextObject, eArcObject, eTrackObject));',
         '  It.AddFilter_LayerSet(MkSet(eTopOverlay, eBottomOverlay));', '  It.AddFilter_Method(eProcessAll);', '  O := It.FirstPCBObject;',
         '  while O <> nil do begin if not O.InComponent then Lst.Add(O); O := It.NextPCBObject; end;', '  Board.BoardIterator_Destroy(It);',
         '  for I := 0 to Lst.Count - 1 do Board.RemovePCBObject(Lst.Items[I]);', "  L('cleared free silk ' + IntToStr(Lst.Count));", 'end;', '',
         'procedure Tx(S : String; X, Y, H : Double; Lyr : Integer; TTF, Mir : Boolean);', 'var T : IPCB_Text;', 'begin',
         '  T := PCBServer.PCBObjectFactory(eTextObject, eNoDimension, eCreate_Default);',
         '  T.Layer := Lyr; T.Text := S; T.Size := MM(H); T.Width := MM(0.15);',
         "  if TTF then begin T.UseTTFonts := True; T.FontName := 'Arial'; T.Bold := True; end else T.UseTTFonts := False;",
         '  T.MirrorFlag := Mir;', '  T.XLocation := OX + MM(X); T.YLocation := OY + MM(Y);',
         '  Board.AddPCBObject(T);', 'end;', '',
         'procedure Dot(X, Y : Double);', 'var A : IPCB_Arc;', 'begin',
         '  A := PCBServer.PCBObjectFactory(eArcObject, eNoDimension, eCreate_Default);',
         '  A.XCenter := OX + MM(X); A.YCenter := OY + MM(Y); A.Radius := MM(0.15); A.LineWidth := MM(0.25);',
         '  A.StartAngle := 0; A.EndAngle := 360; A.Layer := eTopOverlay;', '  Board.AddPCBObject(A);', 'end;', '',
         'procedure Des(Ref : String; X, Y : Double);', 'var C : IPCB_Component;', 'begin',
         '  C := Board.GetPcbComponentByRefDes(Ref);', "  if C = nil then begin L('ERROR missing ' + Ref); exit; end;",
         '  C.NameAutoPosition := eAutoPos_Manual;', '  C.Name.BeginModify;', '  C.Name.Rotation := 0;',
         '  C.Name.MoveToXY(OX + MM(X), OY + MM(Y));', '  C.Name.EndModify;', '  C.Name.GraphicallyInvalidate;', 'end;', '',
         'procedure SilkApply;', 'begin', "  StartLog('SilkApply');", '  if not OpenBoard then exit;', '  PCBServer.PreProcess;', '  try', '    ClearFreeSilk;']
    for ref, (x, y) in DES.items():
        L.append("    Des('%s', %.3f, %.3f);" % (ref, x, y))
    for (x, y) in PIN1:
        L.append('    Dot(%.3f, %.3f);' % (x, y))
    for text, x, y, h, layer, ttf, mir in FREE:
        if mir:   # mirrored bottom text: location is the right end seen from top
            w, _ = est_w(text, h, ttf); x = x + w - 0.2
        L.append("    Tx(%s, %.3f, %.3f, %.2f, %s, %s, %s);" % (pas_str(text), x, y, h, 'eTopOverlay' if layer == 'TO' else 'eBottomOverlay', 'True' if ttf else 'False', 'True' if mir else 'False'))
    L += ['  finally', '    PCBServer.PostProcess;', '  end;', "  L('silk applied');", '  SaveBoard;', 'end;', '']
    return '\n'.join(L)

if __name__ == '__main__':
    for r_ in report: print(r_)
    print('footprint-silk issues:', len(fp_issues)); [print('  ', f) for f in fp_issues[:20]]
    print('designators=%d free=%d pin1=%d fails=%s' % (len(DES), len(FREE), len(PIN1), fails))
    open(os.path.join(HERE, 'Silk.pas'), 'w', encoding='utf-8').write(write_pas())
    open(os.path.join(HERE, 'silk_plan.txt'), 'w', encoding='utf-8').write('\n'.join(report) + '\n')
