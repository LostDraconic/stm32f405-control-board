"""Compare Altium copper readback (evidence/G13_copper_readback_after_reopen.csv) with the layout.py model."""
import csv, sys, os, importlib.util
HERE = os.path.dirname(os.path.abspath(__file__))
sys.argv = ['layout.py']
spec = importlib.util.spec_from_file_location('LY', os.path.join(HERE, 'layout.py')); LY = importlib.util.module_from_spec(spec); spec.loader.exec_module(LY)
r2 = lambda v: round(v + 1e-9, 2)
def key_seg(net, lay, a, b, w):
    a, b = (r2(a[0]), r2(a[1])), (r2(b[0]), r2(b[1]))
    return (net, lay, min(a, b), max(a, b), r2(w))
model_t = sorted(key_seg(n, l, a, b, w) for n, l, w, pts in LY.R for a, b in zip(pts, pts[1:]))
model_v = sorted((n, r2(x), r2(y)) for n, x, y in LY.V)
rb_t, rb_v = [], []
for row in csv.DictReader(open(os.path.join(HERE, '..', 'evidence', 'G13_copper_readback_after_reopen.csv'))):
    if row['kind'] == 'track':
        rb_t.append(key_seg(row['net'], row['layer'], (float(row['x1']), float(row['y1'])), (float(row['x2']), float(row['y2'])), float(row['width'])))
    elif row['kind'] == 'via':
        rb_v.append((row['net'], r2(float(row['x1'])), r2(float(row['y1']))))
rb_t.sort(); rb_v.sort()
print('model tracks %d / readback %d; model vias %d / readback %d' % (len(model_t), len(rb_t), len(model_v), len(rb_v)))
mt = set(model_t) ^ set(rb_t); mv = set(model_v) ^ set(rb_v)
print('track differences:', sorted(mt) or 'none'); print('via differences:', sorted(mv) or 'none')
print('RESULT:', 'IDENTICAL' if not mt and not mv and len(model_t) == len(rb_t) and len(model_v) == len(rb_v) else 'DIFFERENT')
