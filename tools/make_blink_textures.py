import sys, os
from collections import Counter, deque
from PIL import Image, ImageDraw
SRC = sys.argv[1]; OUT = sys.argv[2]
FX0, FY0, FX1, FY1 = 134, 132, 252, 250  # front of the head in the skin atlas
def dist(a, b): return sum((x - y) ** 2 for x, y in zip(a, b)) ** 0.5
report = []
for c in 'abcdefghijklmnopqr':
    im = Image.open(os.path.join(SRC, f'texture-{c}.png')).convert('RGBA')
    px = im.load(); W, H = FX1 - FX0, FY1 - FY0
    band = [px[FX0 + x, FY0 + y][:3] for y in range(int(H * .42), int(H * .62)) for x in range(int(W * .1), int(W * .9))]
    skin = Counter(band).most_common(1)[0][0]
    y0, y1 = int(H * .40), int(H * .72)
    mask = {(x, y) for y in range(y0, y1) for x in range(W) if dist(px[FX0 + x, FY0 + y][:3], skin) > 35}
    comps, seen = [], set()
    for p in mask:
        if p in seen: continue
        q = deque([p]); seen.add(p); pts = []
        while q:
            a = q.popleft(); pts.append(a)
            for d in ((1,0),(-1,0),(0,1),(0,-1)):
                n = (a[0]+d[0], a[1]+d[1])
                if n in mask and n not in seen: seen.add(n); q.append(n)
        xs = [p[0] for p in pts]; ys = [p[1] for p in pts]
        bx0, bx1, by0, by1 = min(xs), max(xs), min(ys), max(ys)
        w, h = bx1 - bx0 + 1, by1 - by0 + 1
        if .1 * W <= w <= .30 * W and .05 * H <= h <= .26 * H and bx0 > 2 and bx1 < W - 3 and by0 > y0:
            comps.append(dict(b=(bx0, by0, bx1, by1), cx=(bx0 + bx1) / 2, cy=(by0 + by1) / 2, w=w, h=h, n=len(pts)))
    best = None
    for i in range(len(comps)):
        for j in range(i + 1, len(comps)):
            A, B = comps[i], comps[j]
            if abs(A['cy'] - B['cy']) > .05 * H or abs(A['w'] - B['w']) > .06 * W: continue
            sym = abs((A['cx'] + B['cx']) / 2 - W / 2)
            if sym > .1 * W or abs(A['cx'] - B['cx']) < .2 * W: continue
            score = sym + abs(A['cy'] - B['cy'])
            if best is None or score < best[0]: best = (score, A, B)
    MANUAL = {'f': [(19, 54, 38, 72), (80, 50, 100, 71)], 'l': [(21, 55, 36, 70), (80, 55, 96, 70)], 'm': [(14, 49, 36, 71), (79, 54, 98, 72)],
              'n': [(18, 54, 37, 69), (80, 54, 99, 69)], 'o': [(20, 60, 35, 69), (80, 60, 95, 69)]}
    if c in MANUAL: best = (0,) + tuple(dict(b=b, h=b[3] - b[1] + 1) for b in MANUAL[c])
    if not best: report.append((c, 'skipped')); continue
    d = ImageDraw.Draw(im)
    for E in best[1:]:
        bx0, by0, bx1, by1 = E['b']
        ring = [px[FX0 + x, FY0 + y][:3] for x in range(bx0 - 2, bx1 + 3) for y in (by0 - 2, by1 + 2) if 0 <= x < W]
        ring += [px[FX0 + x, FY0 + y][:3] for y in range(by0, by1 + 1) for x in (bx0 - 2, bx1 + 2)]
        local = Counter(ring).most_common(1)[0][0]
        lid = tuple(int(v * .45) for v in local)
        d.rectangle([FX0 + bx0 - 1, FY0 + by0 - 1, FX0 + bx1 + 1, FY0 + by1 + 1], fill=local + (255,))
        th = max(3, round(E['h'] * .28)); my = FY0 + by0 + round(E['h'] * .6)
        d.rectangle([FX0 + bx0, my - th // 2, FX0 + bx1, my - th // 2 + th - 1], fill=lid + (255,))
    im.convert('P', palette=Image.ADAPTIVE, colors=64).save(os.path.join(OUT, f'texture-{c}-blink.png'), optimize=True)
    report.append((c, 'ok', best[1]['b'], best[2]['b']))
for r in report: print(*r)
