#!/usr/bin/env python3
"""Lihaskartan piirros (assets/body/body.json) Ryan Gravesin SVG-kuvista.

  python3 tools/body_map.py <kansio, jossa muscle_layer_front.svg ja muscle_layer_back.svg>

Lähde: Ryan Graves, https://www.figma.com/community/file/1320468164820924031 (CC BY 4.0), SVG-tiedostot paketista
flutter_body_atlas 0.2.3 (pub.dev, assets/svg). Muutokset alkuperäiseen: lihakset yhdistetty Gievran lihasryhmiin,
koordinaatit pyöristetty, erilliset ääriviivat ja pienet yksityiskohdat jätetty pois, alaselän alue piirretty lisää.
Lähde ja muutokset kerrotaan sovelluksessa (Tietoa › Lisenssit).
"""
import json
import os
import re
import sys
import xml.etree.ElementTree as ET

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MIN_SIZE = 9  # pienemmät palat (alle noin 2 dp kuvassa) ovat vain harmaata kohinaa

# SVG:n tunniste ilman puolta (_l/_r) -> Gievran lihas (lib/program_check.dart muscleNames).
FRONT = {
    'pectoralis_major': 'rinta', 'anterior_deltoid': 'etuolkapää', 'lateral_deltoid': 'sivuolkapää',
    'trapezius_upper': 'yläselkä', 'latissimus_dorsi': 'leveä selkälihas',
    'biceps_brachii_caput_breve': 'hauis', 'biceps_brachii_caput_longum': 'hauis',
    'triceps_brachii_caput_laterale': 'ojentaja', 'triceps_brachii_caput_longum': 'ojentaja',
    'brachioradialis': 'kyynärvarret', 'extensor_carpi_radialis_longus': 'kyynärvarret',
    'flexor_carpi_radialis': 'kyynärvarret', 'flexor_digitorum_superficialis': 'kyynärvarret',
    'palmaris_longus': 'kyynärvarret', 'pronator_teres': 'kyynärvarret', 'pronator_quadratus': 'kyynärvarret',
    'rectus_femoris': 'etureisi', 'vastus_lateralis': 'etureisi', 'vastus_medialis': 'etureisi',
    'sartoris': 'etureisi', 'adductor_longus': 'lähentäjät', 'gracilis': 'lähentäjät', 'pectineus': 'lähentäjät',
    'gluteus_medius_2': 'pakara', 'semitendinosus': 'takareisi', 'gastrocnemius': 'pohje',
    **{f'rectus_abdominis_{i}': 'vatsa' for i in range(1, 5)},
    **{f'external_oblique_{i}': 'vatsa' for i in range(1, 9)},
}
BACK = {
    'trapezius_upper': 'yläselkä', 'trapezius_middle': 'yläselkä', 'trapezius_lower': 'yläselkä',
    'infraspinatus': 'yläselkä', 'latissimus_dorsi': 'leveä selkälihas',
    'posterior_deltoid': 'takaolkapää', 'lateral_deltoid': 'sivuolkapää',
    'triceps_brachii_caput_laterale': 'ojentaja', 'triceps_brachii_caput_longum': 'ojentaja',
    'triceps_brachii_caput_mediale': 'ojentaja', 'anconeus': 'kyynärvarret', 'brachioradialis': 'kyynärvarret',
    'extensor_carpi_ulnaris': 'kyynärvarret', 'extensor_digitorum': 'kyynärvarret',
    'flexor_carpi_ulnaris': 'kyynärvarret', 'external_oblique_1': 'vatsa',
    'gluteus_maximus': 'pakara', 'gluteus_medius_1': 'pakara', 'gluteus_medius_2': 'pakara',
    'biceps_femoris': 'takareisi', 'semimembranosus_1': 'takareisi', 'semimembranosus_2': 'takareisi',
    'semitendinosus': 'takareisi', 'adductor_magnus': 'lähentäjät', 'gastrocnemius': 'pohje',
}
# Alaselkä (selän ojentajat) ei ole kuvassa omana lihaksenaan: alue leveiden selkälihasten ja pakaroiden välissä.
LOWER_BACK = ('M298 346C301 372 306 392 316 404C319 420 325 434 332 444C334 466 326 492 316 508C310 517 304 521 298 521'
              'C292 521 286 517 280 508C270 492 262 466 264 444C271 434 277 420 280 404C290 392 295 372 298 346Z')


def num(v):
    return f'{v:.1f}'.rstrip('0').rstrip('.').replace('-0', '0') if abs(v) < .05 else f'{v:.1f}'.removesuffix('.0')


def convert(d):
    """Absoluuttiset M, L, H, V, C, Z -> M, L, C, Z, yksi desimaali. Palauttaa (polku, koko)."""
    tok = re.findall(r'[A-Za-z]|-?(?:\d+\.?\d*|\.\d+)(?:e-?\d+)?', d)
    out, i, cmd, x, y, sx, sy, xs, ys = [], 0, None, 0.0, 0.0, 0.0, 0.0, [], []
    while i < len(tok):
        if tok[i].isalpha():
            cmd = tok[i]
            i += 1
            if cmd == 'Z':
                out.append('Z')
                x, y = sx, sy
                continue
        n = {'M': 2, 'L': 2, 'H': 1, 'V': 1, 'C': 6}[cmd]
        a = [float(t) for t in tok[i:i + n]]
        i += n
        if cmd == 'H':
            a = [a[0], y]
        elif cmd == 'V':
            a = [x, a[0]]
        x, y = a[-2:]
        if cmd == 'M':
            sx, sy = x, y
        out.append(('L' if cmd in 'HV' else cmd) + ' '.join(num(v) for v in a))
        xs += a[0::2]
        ys += a[1::2]
        if cmd == 'M':
            cmd = 'L'
    return ''.join(out), max(max(xs) - min(xs), max(ys) - min(ys))


def main(src):
    out = {}
    for side, names in (('front', FRONT), ('back', BACK)):
        root = ET.parse(os.path.join(src, f'muscle_layer_{side}.svg')).getroot()
        _, _, w, h = (float(v) for v in root.get('viewBox').split())
        base, shapes, used = '', [], set()  # alkuperäinen järjestys: osa lihaksista on toisten alla
        for e in root.iter('{http://www.w3.org/2000/svg}path'):
            d, size = convert(e.get('d'))
            ident = e.get('id') or ''
            name = re.sub(r'_[lr]$', '', ident)
            if ident == 'underlayer':
                base = d
            elif name in names:
                used.add(name)
                shapes.append([names[name], d])
            elif e.get('fill') not in (None, 'none') and size >= MIN_SIZE:
                shapes.append(['', d])
        if set(names) - used:
            sys.exit(f'{side}: puuttuu kuvasta: {sorted(set(names) - used)}')
        if side == 'back':
            shapes.append(['alaselkä', LOWER_BACK])
        out[side] = {'w': w, 'h': h, 'base': base, 'shapes': shapes}
        print(side, f'{w:.0f}x{h:.0f}', len(shapes), 'palaa', sorted({k for k, _ in shapes if k}))
    dst = os.path.join(ROOT, 'assets', 'body', 'body.json')
    with open(dst, 'w', encoding='utf-8') as f:
        json.dump(out, f, ensure_ascii=False, separators=(',', ':'))
    print(dst, os.path.getsize(dst))


main(sys.argv[1])
