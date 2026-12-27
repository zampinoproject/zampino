"""Lo sfondo della finestra del DMG: arancione di Zampino, tappeto di puntini e una freccia."""
import sys
from PIL import Image, ImageDraw
def fai(s):
    w, h = 620 * s, 400 * s; i = Image.new("RGB", (w, h)); d = ImageDraw.Draw(i)
    a, b = (255, 154, 90), (242, 84, 45)
    for y in range(h):
        t = y / h; d.line([(0, y), (w, y)], fill=tuple(round(a[k] + (b[k] - a[k]) * t) for k in range(3)))
    m = Image.new("L", (w * 2, h * 2), 0); e = ImageDraw.Draw(m); p = 22 * s * 2
    for x in range(p // 2, w * 2, p):
        for y in range(p // 2, h * 2, p):
            r = 1.6 * s * 2; e.ellipse([x - r, y - r, x + r, y + r], fill=46)
    c = 190 * s * 2; x0, x1 = 268 * s * 2, 352 * s * 2; t = 7 * s * 2
    e.line([(x0, c), (x1, c)], fill=235, width=t); q = 20 * s * 2
    e.line([(x1 - q, c - q), (x1, c), (x1 - q, c + q)], fill=235, width=t, joint="curve")
    for x, y in [(x0, c), (x1, c), (x1 - q, c - q), (x1 - q, c + q)]: e.ellipse([x - t / 2, y - t / 2, x + t / 2, y + t / 2], fill=235)
    m = m.resize((w, h), Image.LANCZOS); i.paste((255, 247, 235), mask=m); return i
fai(1).save(sys.argv[1] + "/sfondo.png", dpi=(72, 72)); fai(2).save(sys.argv[1] + "/sfondo@2x.png", dpi=(144, 144))
