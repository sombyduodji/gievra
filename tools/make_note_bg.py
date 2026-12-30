#!/usr/bin/env python3
"""Treeni-ilmoituksen taustakuvat (note_bg_gym/run/walk/other.png, 960×400) android/app/src/main/res/drawable-nodpi/.

Alkuperä: piirretty tällä skriptillä (Pillow) Gievraa varten 2026-11-13, tunturimaisema 2026-12-30; ei kolmannen osapuolen kuvia, fontteja eikä
metatietoja. Lisenssi sama kuin sovelluksella (GPL-3.0-or-later). Aja repon juuresta: python3 tools/make_note_bg.py
"""
import os
os.chdir(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from PIL import Image, ImageDraw
W, H, S = 960, 400, 2  # S: ylinäytteistys, sileät reunat


def bez(p0, p1, p2, p3, n=40):
    return [tuple((1-t)**3*a + 3*(1-t)**2*t*b + 3*(1-t)*t*t*c + t**3*d for a, b, c, d in zip(p0, p1, p2, p3))
            for t in (i/n for i in range(n+1))]


# Samat tunturit kuin sovelluksen otsikossa (lib/ui/landscape.dart), leveys 390 yksikköä.
FELLS = [(58, [(50, 18, 90, 10, 140, 38), (190, 66, 230, -2, 290, 18), (340, 36, 365, 46, 390, 33)]),
         (88, [(70, 46, 130, 64, 190, 80), (250, 96, 310, 38, 390, 74)]),
         (114, [(90, 86, 170, 106, 240, 108), (310, 109, 340, 88, 390, 104)])]


def scene(name, top, low, slim=False):
    """Yötaivas ja tunturit lajin värissä. Tummat sävyt: valkoinen teksti luettavissa kaikkialla."""
    w, h = W*S, H*S
    im = Image.new('RGB', (w, h))
    d = ImageDraw.Draw(im)
    mix = lambda a, b, t: tuple(round(x*(1-t) + y*t) for x, y in zip(a, b))
    for y in range(h):
        d.line([(0, y), (w, y)], fill=mix(top, low, y/h))
    k = w/390
    X, Y = (lambda v: v*k), (lambda v: h - (150-v)*k*.78)
    for a, b in [(22, 0), (118, -30), (205, -12), (262, -26), (330, -34), (372, -4)]:
        d.ellipse([X(a)-3, Y(b)-3, X(a)+3, Y(b)+3], fill=mix(low, (255, 255, 255), .55))
    for n, (y0, cs) in enumerate(FELLS):
        pts, p = [], (0, Y(y0))
        for a, b, c, e, f, g in cs:
            pts += bez(p, (X(a), Y(b)), (X(c), Y(e)), (X(f), Y(g)))
            p = (X(f), Y(g))
        d.polygon(pts + [(w, h), (0, h)], fill=mix(mix(low, (255, 255, 255), .10), top, n*.42))
    if slim:  # tiivis ilmoitus näyttää vain matalan kaistaleen: ei kahvakuulaa, joka leikkautuisi
        im.crop((0, round(h*.38), w, round(h*.78))).resize((W, round(H*.4)), Image.LANCZOS).save(
            f'android/app/src/main/res/drawable-nodpi/{name}_slim.png', optimize=True)
        return
    # Kahvakuula tunturin rinteellä oikeassa alakulmassa, tekstien vierellä.
    c, ox, oy, r = mix(low, (255, 255, 255), .30), X(326), Y(128), 13*k
    d.arc([ox-r*.62, oy-r*2.3, ox+r*.62, oy-r*.7], 160, 380, fill=c, width=int(r*.32))
    d.ellipse([ox-r, oy-r*1.45, ox+r, oy+r*.55], fill=c)
    im.resize((W, H), Image.LANCZOS).save(f'android/app/src/main/res/drawable-nodpi/{name}.png', optimize=True)


for slim in (False, True):
    scene('note_bg_gym', (38, 12, 14), (98, 28, 26), slim)      # sali: punainen
    scene('note_bg_run', (8, 32, 22), (18, 84, 50), slim)       # juoksu: vihreä
    scene('note_bg_walk', (8, 32, 40), (16, 76, 86), slim)      # kävely: turkoosi
    scene('note_bg_other', (11, 29, 63), (31, 78, 121), slim)   # muu: sovelluksen yötaivas
